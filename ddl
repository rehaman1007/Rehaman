
import axios from "axios";
import { jwtDecrypt } from "jose";
import { resolveConfig } from "../config/EnvironmentConfig";
import { tokenRefreshed, logoutSuccess } from "../store/slices/authSlice";
import { encryptPayload, decryptPayload } from "../utils/cryptoUtil";

let store;

export const injectStore = (_store) => {
  store = _store;
};

const api = axios.create({
  baseURL: "",
  withCredentials: true,
  headers: {
    "Content-Type": "application/json",
  },
});

const authClient = axios.create({
  baseURL: "",
  withCredentials: true,
  headers: {
    "Content-Type": "application/json",
  },
});

// --------------------------------------------------
// Helper: Parse JSON / Blob / ArrayBuffer responses
// --------------------------------------------------

const parseErrorResponse = async (data) => {
  if (!data) return {};

  if (data instanceof Blob) {
    try {
      const text = await data.text();
      return JSON.parse(text);
    } catch {
      return {};
    }
  }

  if (data instanceof ArrayBuffer) {
    try {
      const text = new TextDecoder("utf-8").decode(data);
      return JSON.parse(text);
    } catch {
      return {};
    }
  }

  if (typeof data === "string") {
    try {
      return JSON.parse(data);
    } catch {
      return {};
    }
  }

  if (typeof data === "object") {
    return data;
  }

  return {};
};

// --------------------------------------------------
// Request Interceptor
// --------------------------------------------------

api.interceptors.request.use(
  async (config) => {
    const state = store?.getState();

    const token = state?.auth?.token;
    const sessionKey = state?.auth?.payloadEncryptionKey;

    const isAuthRoute = config.url?.includes("/auth");

    if (isAuthRoute) {
      delete config.headers.Authorization;
    } else if (token) {
      config.headers.Authorization = `Bearer ${token}`;
    }

    if (!config.headers["X-Request-Type"]) {
      config.headers["X-Request-Type"] = "*";
    }

    const excludedUrls = [
      "/auth/",
      "/admin-support/",
      "/report-builder/",
      "/template-config/",
      "/reports/",
      "/communication/",
    ];

    const shouldSkipEncryption = excludedUrls.some((url) =>
      config.url?.includes(url),
    );

    if (
      !shouldSkipEncryption &&
      ["post", "put", "patch"].includes(
        config.method?.toLowerCase(),
      ) &&
      config.data &&
      !(config.data instanceof FormData)
    ) {
      if (sessionKey) {
        const encryptedString = await encryptPayload(
          config.data,
          sessionKey,
        );

        config.data = encryptedString;
        config.headers["X-Encrypted-Payload"] = "true";
        config.headers["Content-Type"] = "application/json";
      }
    }

    return config;
  },
  (error) => Promise.reject(error),
);

// --------------------------------------------------
// Token Refresh Queue
// --------------------------------------------------

let isRefreshing = false;
let failedQueue = [];

const processQueue = (error, token = null) => {
  failedQueue.forEach((promise) => {
    if (error) {
      promise.reject(error);
    } else {
      promise.resolve(token);
    }
  });

  failedQueue = [];
};

// --------------------------------------------------
// Response Interceptor
// --------------------------------------------------

api.interceptors.response.use(
  async (response) => {
    // Do not decrypt binary download responses.
    if (
      response.config.responseType === "blob" ||
      response.config.responseType === "arraybuffer"
    ) {
      return response;
    }

    const isEncrypted =
      response.headers["x-encrypted-response"] === "true";

    if (isEncrypted && response.data) {
      const state = store?.getState();
      const sessionKey = state?.auth?.payloadEncryptionKey;

      if (sessionKey) {
        try {
          const decryptedJsonString = await decryptPayload(
            response.data.encryptedResponse,
            sessionKey,
          );

          response.data = JSON.parse(decryptedJsonString);
        } catch (error) {
          console.error("Failed to decrypt response", error);
          return Promise.reject(error);
        }
      }
    }

    return response;
  },

  async (error) => {
    const originalRequest = error.config;

    if (!originalRequest) {
      return Promise.reject(error);
    }

    // --------------------------------------------------
    // Parse binary error responses before reading errorCode.
    // --------------------------------------------------

    if (error.response?.data) {
      error.response.data = await parseErrorResponse(
        error.response.data,
      );
    }

    const status = error.response?.status;

    const errorCode =
      error.response?.data?.error ||
      error.response?.data?.code;

    // --------------------------------------------------
    // SCENARIO 1: Concurrent Login / Session Invalidated
    // --------------------------------------------------

    if (
      status === 401 &&
      [
        "CONCURRENT_LOGIN",
        "SESSION_EXPIRED",
        "AUTH_ERROR",
        "INVALID_TOKEN",
      ].includes(errorCode)
    ) {
      window.dispatchEvent(
        new CustomEvent("auth:session-expired", {
          detail: { reason: errorCode },
        }),
      );

      store?.dispatch(logoutSuccess());

      return Promise.reject(error);
    }

    // --------------------------------------------------
    // SCENARIO 2: Access Token Expired
    // --------------------------------------------------

    if (
      status === 401 &&
      errorCode === "TOKEN_EXPIRED" &&
      !originalRequest._retry
    ) {
      // Mark before queueing to prevent repeated retries.
      originalRequest._retry = true;

      // Wait if another request is already refreshing.
      if (isRefreshing) {
        return new Promise((resolve, reject) => {
          failedQueue.push({
            resolve: (token) => {
              originalRequest.headers.Authorization =
                `Bearer ${token}`;

              resolve(api(originalRequest));
            },
            reject,
          });
        });
      }

      isRefreshing = true;

      try {
        const response = await authClient.post(
          `${resolveConfig("/LS") || ""}/auth/refresh-token`,
          {},
        );

        let {
          accessToken,
          payloadEncryptionKey: newPayloadKey,
        } = response?.data?.data || {};

        // Check response headers for the new encryption key.
        if (!newPayloadKey) {
          newPayloadKey =
            response.headers["x-payload-key"];
        }

        if (!accessToken) {
          throw new Error(
            "No access token returned from refresh API.",
          );
        }

        // Use existing encryption key if backend does not rotate it.
        const activeKey =
          newPayloadKey ||
          store?.getState()?.auth?.payloadEncryptionKey;

        if (!activeKey) {
          throw new Error(
            "Missing decryption key for refreshed token.",
          );
        }

        // Decrypt the new JWE access token.
        const secretKey = Uint8Array.from(
          atob(activeKey),
          (c) => c.charCodeAt(0),
        );

        const { payload: user } = await jwtDecrypt(
          accessToken,
          secretKey,
        );

        // Update Redux with refreshed authentication data.
        store.dispatch(
          tokenRefreshed({
            token: accessToken,
            user,
            payloadEncryptionKey: activeKey,
          }),
        );

        // Update default authorization header.
        api.defaults.headers.common.Authorization =
          `Bearer ${accessToken}`;

        // Resolve all queued requests.
        processQueue(null, accessToken);

        // Retry the original request.
        originalRequest.headers.Authorization =
          `Bearer ${accessToken}`;

        return api(originalRequest);

      } catch (refreshError) {
        // Reject all queued requests.
        processQueue(refreshError, null);

        store?.dispatch(logoutSuccess());

        window.dispatchEvent(
          new CustomEvent("auth:session-expired", {
            detail: {
              reason: "SESSION_EXPIRED",
            },
          }),
        );

        return Promise.reject(refreshError);

      } finally {
        isRefreshing = false;
      }
    }

    // --------------------------------------------------
    // SCENARIO 3: Rate Limiting
    // --------------------------------------------------

    if (status === 429) {
      const retryHeader =
        error.response?.headers?.["retry-after"] ||
        error.response?.headers?.["x-retry-time"];

      const seconds = Number(retryHeader);

      let waitTimeText = "a few minutes";

      if (!Number.isNaN(seconds) && seconds > 0) {
        if (seconds < 60) {
          waitTimeText =
            `${seconds} ${seconds === 1 ? "second" : "seconds"}`;
        } else {
          const minutes = Math.ceil(seconds / 60);

          waitTimeText =
            `${minutes} ${minutes === 1 ? "minute" : "minutes"}`;
        }
      }

      const errorMessage =
        error.response?.data?.message ||
        `Please wait for ${waitTimeText} before trying again.`;

      const rateLimitMsg =
        `You have made too many attempts. ${errorMessage}`;

      window.dispatchEvent(
        new CustomEvent("api:rate-limit", {
          detail: {
            message: rateLimitMsg,
            retryAfter: seconds || null,
          },
        }),
      );

      return Promise.reject(error);
    }

    return Promise.reject(error);
  },
);

export default api;







import {
  useState,
  useCallback,
  useRef,
  useEffect,
} from "react";

import { useSelector } from "react-redux";
import { useLocation } from "react-router-dom";

import api from "../config/axiosConfig";
import { resolveConfig } from "../config/EnvironmentConfig";
import { convertToKebabCase } from "../utils/CommonUtilities";

const useApi = () => {
  const [data, setData] = useState(null);
  const [error, setError] = useState(null);
  const [loading, setLoading] = useState(false);

  const activeRequests = useRef(new Set());
  const latestController = useRef(null);

  const location = useLocation();

  const menus = useSelector((state) => state.menus.menus);

  const selectedMenuItem = useSelector(
    (state) => state.menus.selectedMenuItem,
  );

  // --------------------------------------------------
  // Find Menu Item
  // --------------------------------------------------

  const findMenuItem = useCallback((items, route) => {
    if (!items?.length) return null;

    for (const item of items) {
      if (item.route === route) return item;

      if (item.children?.length) {
        if (route.includes("/choose-option/")) {
          const param = route.split("/choose-option/")[1];

          if (param === convertToKebabCase(item.title)) {
            return item;
          }
        }

        const found = findMenuItem(item.children, route);

        if (found) return found;
      }
    }

    return null;
  }, []);

  // --------------------------------------------------
  // Request Type
  // --------------------------------------------------

  const xRequestType = (() => {
    const currentMenu = findMenuItem(
      menus,
      location.pathname,
    );

    return (
      currentMenu?.requestType ||
      selectedMenuItem?.requestType ||
      "*"
    );
  })();

  // --------------------------------------------------
  // Cancel All Requests
  // --------------------------------------------------

  const cancelAllRequests = useCallback(() => {
    activeRequests.current.forEach((controller) => {
      controller.abort();
    });

    activeRequests.current.clear();
    latestController.current = null;
  }, []);

  // --------------------------------------------------
  // Cancel Latest Request
  // --------------------------------------------------

  const cancelApi = useCallback(() => {
    if (latestController.current) {
      latestController.current.abort();

      activeRequests.current.delete(
        latestController.current,
      );

      latestController.current = null;
    }
  }, []);

  // --------------------------------------------------
  // Cleanup on Unmount
  // --------------------------------------------------

  useEffect(() => {
    return () => cancelAllRequests();
  }, [cancelAllRequests]);

  // --------------------------------------------------
  // API Call
  // --------------------------------------------------

  const callApi = useCallback(
    async (
      url,
      payload = null,
      method = "GET",
      responseType = "json",
      contentType = "application/json",
      extraConfig = {},
      returnDataOnly = true,
    ) => {
      setLoading(true);
      setError(null);

      const parts = url.split("/");

      const service = parts[1];

      const resolved = resolveConfig(`/${service}`);

      parts[1] = resolved;

      const finalUrl = parts.slice(1).join("/");

      const controller = new AbortController();

      activeRequests.current.add(controller);

      latestController.current = controller;

      try {
        const config = {
          method,

          url: finalUrl,

          data:
            method.toUpperCase() !== "GET"
              ? payload
              : undefined,

          params:
            method.toUpperCase() === "GET"
              ? payload
              : undefined,

          responseType,

          signal: controller.signal,

          headers: {
            "Content-Type": contentType,
            "X-Request-Type": xRequestType,
            ...(extraConfig.headers || {}),
          },

          ...extraConfig,
        };

        // --------------------------------------------------
        // Axios automatically handles token refresh.
        // This also applies to Blob / ArrayBuffer downloads.
        // --------------------------------------------------

        const response = await api(config);

        setData(response.data);

        return returnDataOnly || responseType === "json"
          ? response.data
          : response;

      } catch (err) {
        // --------------------------------------------------
        // Handle Cancelled Requests
        // --------------------------------------------------

        const isCancelled =
          controller.signal.aborted ||
          err?.code === "ERR_CANCELED" ||
          err?.name === "CanceledError" ||
          err?.name === "AbortError";

        if (isCancelled) {
          return;
        }

        setError(err);

        // --------------------------------------------------
        // Handle Rate Limiting
        // --------------------------------------------------

        if (err?.response?.status === 429) {
          const retryTime =
            err.response.headers?.["retry-after"] ||
            err.response.headers?.["x-retry-time"];

          const msg =
            retryTime && !isNaN(Number(retryTime))
              ? `Too many requests. Please retry after ${retryTime} seconds.`
              : "Too many requests. Please try again after sometime.";

          console.error(msg);

          throw err?.response?.data || err?.response;
        }

        // --------------------------------------------------
        // Handle Binary Error Responses
        // --------------------------------------------------

        if (
          responseType === "arraybuffer" &&
          err?.response?.data instanceof ArrayBuffer
        ) {
          try {
            const decoder = new TextDecoder("utf-8");

            const jsonString = decoder.decode(
              err.response.data,
            );

            const jsonObject = JSON.parse(jsonString);

            throw jsonObject;

          } catch (parseError) {
            if (parseError instanceof SyntaxError) {
              throw {
                message:
                  "Something went wrong, kindly try again.",
              };
            }

            throw parseError;
          }
        }

        if (
          responseType === "blob" &&
          err?.response?.data instanceof Blob
        ) {
          try {
            const jsonString =
              await err.response.data.text();

            const jsonObject = JSON.parse(jsonString);

            throw jsonObject;

          } catch (parseError) {
            if (parseError instanceof SyntaxError) {
              throw {
                message:
                  "Something went wrong, kindly try again.",
              };
            }

            throw parseError;
          }
        }

        // --------------------------------------------------
        // Handle HTTP Errors
        // --------------------------------------------------

        if (err?.response?.status !== 401) {
          console.error(
            err?.response?.data?.message ||
              err?.response?.data?.error ||
              "An error occurred",
          );
        }

        // Axios interceptor has already attempted token refresh.
        // Pass the parsed backend error to the component.
        throw (
          err?.response?.data ||
          err?.response ||
          err
        );

      } finally {
        activeRequests.current.delete(controller);

        if (latestController.current === controller) {
          latestController.current = null;
        }

        setLoading(false);
      }
    },
    [xRequestType],
  );

  return {
    data,
    error,
    loading,
    callApi,
    cancelAllRequests,
    cancelApi,
  };
};

export default useApi;
