How to refresh token even on download api calls

my ussage when triggering this call token is not refreshing 
const handleFetchReportData = async () => {
    if (!selectedReport?.fileName || !selectedDate) return;

    if (dateError) {
      showSnackBar(getErrorMessage(dateError), "error");
      return;
    }

    setIsLoading(true);
    setIsDownloading(true);
    setDownloadedBytes(0);

    const payload = {
      moduleType: moduleType,
      fileName: selectedReport.fileName,
      date: selectedDate.format("YYYY-MM-DD"),
      roleId: user.role,
      format: reportFormat,
    };

    try {
      const response = await callApi(
        "/RS/reports/download",
        payload,
        "POST",
        "blob",
        "application/json",
        {
          onDownloadProgress: (event) => {
            setIsDownloading(true);
            if (event && typeof event.loaded === "number") {
              setDownloadedBytes(event.loaded);
            }
          },
        },
        false,
      );

      if (response.data && response.data.size > 22) {
        const contentDisposition =
          response.headers["content-disposition"] ||
          response.headers["Content-Disposition"];

        let filename = "report.zip";
        if (
          contentDisposition &&
          contentDisposition.indexOf("attachment") !== -1
        ) {
          const filenameMatch = contentDisposition.match(/filename="(.+?)"/);
          if (filenameMatch && filenameMatch.length > 1) {
            filename = filenameMatch[1];
          }
        }

        const downloadUrl = window.URL.createObjectURL(response.data);
        const a = document.createElement("a");
        a.href = downloadUrl;
        a.download = filename;
        document.body.appendChild(a);
        a.click();
        a.remove();
        window.URL.revokeObjectURL(downloadUrl);
        showSnackBar(
          `Reports "${filename}" downloaded successfully`,
          "success",
        );
      } else {
        showSnackBar("No reports found", "warning");
      }
    } catch (error) {
      console.log("error", error);

      if (error?.name === "CanceledError" || error?.code === "ERR_CANCELED") {
        console.log("Download cancelled by user.");
        return;
      }

      if (error && error instanceof Blob) {
        const reader = new FileReader();
        reader.onload = () => {
          try {
            const errorJson = JSON.parse(reader.result);
            console.error(errorJson.message);
            showSnackBar(errorJson.message || "No reports found", "error");
          } catch (e) {
            console.error(e);
            showSnackBar("Something went wrong, kindly try again.", "error");
          }
        };
        reader.readAsText(error);
      } else {
        showSnackBar("Network Error: Could not connect to server", "error");
      }
    } finally {
      setIsLoading(false);
      setIsDownloading(false);
      setDownloadedBytes(0);
    }
  };
  
  
import axios from "axios";
import { jwtDecrypt } from "jose"; // <-- Added import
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

// --- Request Interceptor ---
api.interceptors.request.use(
  async (config) => {
    const state = store?.getState();
    const token = state?.auth?.token;
    const sessionKey = state?.auth?.payloadEncryptionKey;

    const isAuthRoute = config.url?.includes("/auth");

    if (isAuthRoute) {
      delete config.headers.Authorization;
    } else {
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
      ["post", "put", "patch"].includes(config.method?.toLowerCase()) &&
      config.data &&
      !(config.data instanceof FormData)
    ) {
      if (sessionKey) {
        const encryptedString = await encryptPayload(config.data, sessionKey);
        config.data = encryptedString;
        config.headers["X-Encrypted-Payload"] = "true";
        config.headers["Content-Type"] = "application/json";
      }
    }
    return config;
  },
  (error) => Promise.reject(error),
);

// --- Response Interceptor ---
let isRefreshing = false;
let failedQueue = [];

const processQueue = (error, token = null) => {
  failedQueue.forEach((prom) => {
    if (error) {
      prom.reject(error);
    } else {
      prom.resolve(token);
    }
  });
  failedQueue = [];
};

api.interceptors.response.use(
  async (response) => {
    const isEncrypted = response.headers["x-encrypted-response"] === "true";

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

    if (!originalRequest || originalRequest._retryCount > 2) {
      return Promise.reject(error);
    }

    const status = error.response?.status;
    const errorCode = error.response?.data?.error || error.response?.data?.code;

    // SCENARIO 1: Concurrent Login / Session Invalidated
    if (
      status === 401 &&
      (errorCode === "CONCURRENT_LOGIN" ||
        errorCode === "SESSION_EXPIRED" ||
        errorCode === "AUTH_ERROR" ||
        errorCode === "INVALID_TOKEN")
    ) {
      window.dispatchEvent(
        new CustomEvent("auth:session-expired", {
          detail: { reason: errorCode },
        }),
      );
      store.dispatch(logoutSuccess());
      return Promise.reject(error);
    }

    // SCENARIO 2: Access Token Expired (Try Refresh)
    if (
      status === 401 &&
      errorCode === "TOKEN_EXPIRED" &&
      !originalRequest._retry
    ) {
      if (isRefreshing) {
        return new Promise(function (resolve, reject) {
          failedQueue.push({
            resolve: (token) => {
              originalRequest.headers["Authorization"] = "Bearer " + token;
              resolve(api(originalRequest));
            },
            reject: (err) => {
              reject(err);
            },
          });
        });
      }

      originalRequest._retry = true;
      isRefreshing = true;

      try {
        const response = await authClient.post(
          `${resolveConfig("/LS") || ""}/auth/refresh-token`,
          {},
        );

        let { accessToken, payloadEncryptionKey: newPayloadKey } =
          response?.data?.data || {};

        // Fallback to check headers in case the backend sends the new key there
        if (!newPayloadKey) {
          newPayloadKey = response.headers["x-payload-key"];
        }

        if (accessToken) {
          // If the backend doesn't rotate the key on refresh, fallback to the existing one in state
          const activeKey =
            newPayloadKey || store.getState()?.auth?.payloadEncryptionKey;

          if (!activeKey) {
            throw new Error("Missing decryption key for refreshed token.");
          }

          // Convert Base64 key and decrypt the new JWE token
          const secretKey = Uint8Array.from(atob(activeKey), (c) =>
            c.charCodeAt(0),
          );
          const { payload: user } = await jwtDecrypt(accessToken, secretKey);

          // 1. Update Redux
          store.dispatch(
            tokenRefreshed({
              token: accessToken,
              user,
              payloadEncryptionKey: activeKey,
            }),
          );

          api.defaults.headers.common.Authorization = `Bearer ${accessToken}`;

          // 2. Process Queue
          processQueue(null, accessToken);

          // 3. Retry Original Request
          originalRequest.headers["Authorization"] = "Bearer " + accessToken;
          return api(originalRequest);
        } else {
          throw new Error("No access token returned");
        }
      } catch (refreshError) {
        processQueue(refreshError, null);
        store.dispatch(logoutSuccess());
        window.dispatchEvent(
          new CustomEvent("auth:session-expired", {
            detail: { reason: "SESSION_EXPIRED" },
          }),
        );
        return Promise.reject(refreshError);
      } finally {
        isRefreshing = false;
      }
    }

    // SCENARIO 3: Rate Limiting / Too Many Requests (429)
    if (status === 429) {
      const retryHeader =
        error.response?.headers?.["retry-after"] ||
        error.response?.headers?.["x-retry-time"];

      const seconds = Number(retryHeader);
      let waitTimeText = "a few minutes";

      if (!Number.isNaN(seconds) && seconds > 0) {
        if (seconds < 60) {
          waitTimeText = `${seconds} ${seconds === 1 ? "second" : "seconds"}`;
        } else {
          const minutes = Math.ceil(seconds / 60);
          waitTimeText = `${minutes} ${minutes === 1 ? "minute" : "minutes"}`;
        }
      }
      const errorMessage =
        error?.response?.data?.message ||
        `Please wait for ${waitTimeText} before trying again.`;
      const rateLimitMsg = `You have made too many attempts. ${errorMessage}`;

      window.dispatchEvent(
        new CustomEvent("api:rate-limit", {
          detail: { message: rateLimitMsg, retryAfter: seconds || null },
        }),
      );

      return Promise.reject(error);
    }

    return Promise.reject(error);
  },
);

export default api;


import { useState, useCallback, useRef, useEffect } from "react";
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
  const latestController = useRef(null); // <-- Track the latest request
  const location = useLocation();

  const menus = useSelector((state) => state.menus.menus);
  const selectedMenuItem = useSelector((state) => state.menus.selectedMenuItem);

  const findMenuItem = useCallback((items, route) => {
    if (!items?.length) return null;
    for (const item of items) {
      if (item.route === route) return item;
      if (item.children?.length) {
        if (route.includes("/choose-option/")) {
          const param = route.split("/choose-option/")[1];
          if (param === convertToKebabCase(item.title)) return item;
        }
        const found = findMenuItem(item.children, route);
        if (found) return found;
      }
    }
    return null;
  }, []);

  const xRequestType = (() => {
    const currentMenu = findMenuItem(menus, location.pathname);
    return currentMenu?.requestType || selectedMenuItem?.requestType || "*";
  })();

  const cancelAllRequests = useCallback(() => {
    activeRequests.current.forEach((controller) => controller.abort());
    activeRequests.current.clear();
    latestController.current = null;
  }, []);

  // NEW: Cancel only the most recent API call
  const cancelApi = useCallback(() => {
    if (latestController.current) {
      latestController.current.abort();
      activeRequests.current.delete(latestController.current);
      latestController.current = null;
    }
  }, []);

  useEffect(() => () => cancelAllRequests(), [cancelAllRequests]);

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
      latestController.current = controller; // <-- Set as the latest request

      try {
        const config = {
          method,
          url: finalUrl,
          data: method !== "GET" ? payload : undefined,
          params: method === "GET" ? payload : undefined,
          responseType,
          signal: controller.signal, // Attach the abort signal
          headers: {
            "Content-Type": contentType,
            "X-Request-Type": xRequestType,
            ...(extraConfig.headers || {}),
          },
          ...extraConfig,
        };

        const response = await api(config);
        setData(response.data);
        return returnDataOnly || responseType == "json"
          ? response.data
          : response;
      } catch (err) {
        // Handle cancelled requests globally
        const isCancelled =
          controller.signal.aborted ||
          err?.code === "ERR_CANCELED" ||
          err?.name === "CanceledError" ||
          err?.name === "AbortError";

        if (isCancelled) {
          return;
        }

        // Existing error handling
        setError(err);

        // Safely pass cancellation errors back to the component without logging them as standard API errors
        if (err?.name === "CanceledError" || err?.code === "ERR_CANCELED") {
          throw err;
        }

        // --- NEW: Handle 429 Locally for Hook Consumers ---
        if (err?.response?.status === 429) {
          const retryTime =
            err.response.headers["retry-after"] ||
            err.response.headers["x-retry-time"];

          const msg =
            retryTime && !isNaN(Number(retryTime))
              ? `Too many requests. Please retry after ${retryTime} seconds.`
              : "Too many requests. Please try again after sometime.";

          console.error(msg);

          throw err?.response?.data || err?.response;
        }

        if (err?.response?.status !== 401) {
          if (responseType == "arraybuffer") {
            const decoder = new TextDecoder("utf-8");

            const jsonString = decoder.decode(err?.response?.data);

            const jsonObject = JSON.parse(jsonString);

            throw jsonObject;
          }

          console.error(
            err.response?.data?.message ||
              err.response?.data?.error ||
              "An error occurred",
          );
        }

        throw err?.response?.data || err?.response;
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

  return { data, error, loading, callApi, cancelAllRequests, cancelApi };
};

export default useApi;

