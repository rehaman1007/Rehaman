import { useCallback, useRef, useState } from "react";
import useApi from "./useApi";
import useCustomSnackbar from "../utils/useCustomSnackbar";
import downloadFile from "../utils/DownloadUtils";

const DEFAULT_ERROR = "Unable to download the Excel file. Please try again.";

const getFileName = (headers, fallbackName) => {
  const disposition =
    headers?.["content-disposition"] || headers?.["Content-Disposition"];

  if (!disposition) {
    return `${fallbackName}.xlsx`;
  }

  const encodedMatch = disposition.match(/filename\*=UTF-8''([^;]+)/i);

  if (encodedMatch?.[1]) {
    try {
      return decodeURIComponent(encodedMatch[1]);
    } catch {
      // Fall through to regular filename.
    }
  }

  const normalMatch = disposition.match(/filename="?([^";]+)"?/i);

  return normalMatch?.[1] || `${fallbackName}.xlsx`;
};

const getErrorMessage = async (error) => {
  const data = error?.response?.data;

  if (data instanceof Blob) {
    try {
      const text = await data.text();
      const parsed = JSON.parse(text);

      return (
        parsed?.message || parsed?.error || parsed?.userMessage || DEFAULT_ERROR
      );
    } catch {
      return DEFAULT_ERROR;
    }
  }

  if (typeof data === "string") {
    try {
      const parsed = JSON.parse(data);

      return parsed?.message || parsed?.error || parsed?.userMessage || data;
    } catch {
      return data || DEFAULT_ERROR;
    }
  }

  return (
    data?.message ||
    data?.error ||
    data?.userMessage ||
    error?.message ||
    DEFAULT_ERROR
  );
};

const useDataGridExport = () => {
  const { callApi } = useApi();
  const snackbar = useCustomSnackbar();

  const [exporting, setExporting] = useState(false);
  const exportingRef = useRef(false);

  const exportExcel = useCallback(
    async ({ apiUrl, method = "GET" }) => {
      if (!apiUrl || exportingRef.current) {
        return;
      }

      exportingRef.current = true;
      setExporting(true);

      let downloadUrl;

      try {
        const response = await callApi(
          apiUrl,
          null,
          method,
          "blob",
          undefined,
          {},
          false,
        );

        const contentDisposition =
          response.headers["content-disposition"] ||
          response.headers["Content-Disposition"];

        let filename = "Master_Export.zip";
        
        if (
          contentDisposition &&
          contentDisposition.indexOf("attachment") !== -1
        ) {
          const filenameMatch = contentDisposition.match(/filename="(.+?)"/);
          if (filenameMatch && filenameMatch.length > 1) {
            filename = filenameMatch[1];
          }
        }

        const downloadResponse = response?.data || response;
        if (downloadResponse && downloadResponse?.byteLength > 0) {
          downloadFile(downloadResponse, "excel", fileName);
          return;
        }

        snackbar(`File downloaded successfully ${fileName}.`, "success");
      } catch (error) {
        const message = await getErrorMessage(error);

        snackbar(message, "error");
      } finally {
        if (downloadUrl) {
          window.setTimeout(() => {
            window.URL.revokeObjectURL(downloadUrl);
          }, 1000);
        }

        exportingRef.current = false;
        setExporting(false);
      }
    },
    [callApi, snackbar],
  );

  return {
    exportExcel,
    exporting,
  };
};

export default useDataGridExport;
