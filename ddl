
import axios from "axios";
import { jwtDecrypt } from "jose";
import { resolveConfig } from "../config/EnvironmentConfig";
import { tokenRefreshed, logoutSuccess } from "../store/slices/authSlice";
import {
  encryptPayload,
  decryptPayload,
} from "../utils/cryptoUtil";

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
// Helper: Parse error response (JSON / Blob / Buffer)
// --------------------------------------------------

const parseErrorResponse = async (data) => {
  if (!data) return {};

  // Already JSON
  if (typeof data === "object" && !(data instanceof Blob)) {
    if (data instanceof ArrayBuffer) {
      try {
        return JSON.parse(new TextDecoder().decode(data));
      } catch {
        return {};
      }
    }

    return data;
  }

  try {
    let text;

    if (data instanceof Blob) {
      text = await data.text();
    } else if (typeof data === "string") {
      text = data;
    } else {
      return {};
    }

    return JSON.parse(text);
  } catch {
    return {};
  }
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
    // Blob / ArrayBuffer downloads should not enter
    // the encrypted JSON response handling.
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
    // IMPORTANT:
    // Convert Blob / ArrayBuffer error responses into JSON
    // BEFORE checking TOKEN_EXPIRED.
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
    // SCENARIO 1: Concurrent Login / Invalid Session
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
      // If another request is already refreshing the token,
      // wait until it finishes.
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

      originalRequest._retry = true;
      isRefreshing = true;

      try {
        // Refresh token using separate Axios instance.
        // This avoids interceptor recursion.

        const response = await authClient.post(
          `${resolveConfig("/LS") || ""}/auth/refresh-token`,
          {},
        );

        let {
          accessToken,
          payloadEncryptionKey: newPayloadKey,
        } = response?.data?.data || {};

        if (!newPayloadKey) {
          newPayloadKey =
            response.headers["x-payload-key"];
        }

        if (!accessToken) {
          throw new Error(
            "No access token returned from refresh API.",
          );
        }

        const activeKey =
          newPayloadKey ||
          store?.getState()?.auth?.payloadEncryptionKey;

        if (!activeKey) {
          throw new Error(
            "Missing decryption key for refreshed token.",
          );
        }

        // Decrypt refreshed JWE token.
        const secretKey = Uint8Array.from(
          atob(activeKey),
          (c) => c.charCodeAt(0),
        );

        const { payload: user } = await jwtDecrypt(
          accessToken,
          secretKey,
        );

        // Update Redux.
        store.dispatch(
          tokenRefreshed({
            token: accessToken,
            user,
            payloadEncryptionKey: activeKey,
          }),
        );

        // Update default Authorization.
        api.defaults.headers.common.Authorization =
          `Bearer ${accessToken}`;

        // Release all queued requests.
        processQueue(null, accessToken);

        // Retry original request with refreshed token.
        originalRequest.headers.Authorization =
          `Bearer ${accessToken}`;

        return api(originalRequest);

      } catch (refreshError) {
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



// Handle Blob errors (fallback)
if (err?.response?.data instanceof Blob) {
  const errorData = await err.response.data.text();

  try {
    const errorJson = JSON.parse(errorData);
    throw errorJson;
  } catch (parseError) {
    if (parseError instanceof SyntaxError) {
      throw {
        message: "Something went wrong, kindly try again.",
      };
    }
    throw parseError;
  }
}

// Handle parsed JSON errors
if (err?.response?.data) {
  throw err.response.data;
}

throw err;
