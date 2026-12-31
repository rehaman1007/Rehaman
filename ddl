
import { useCallback, useRef, useState } from "react";
import useApi from "./useApi";
import useCustomSnackbar from "../utils/useCustomSnackbar";
import downloadFile from "../utils/DownloadUtils";

const DEFAULT_ERROR =
  "Unable to download the Excel file. Please try again.";

const getFileName = (headers) => {
  const contentDisposition =
    headers?.["content-disposition"] ||
    headers?.["Content-Disposition"];

  if (!contentDisposition) {
    return "Master_Export.xlsx";
  }

  // Supports RFC 5987 encoded filenames.
  const encodedMatch = contentDisposition.match(
    /filename\*\s*=\s*(?:UTF-8'')?([^;]+)/i
  );

  if (encodedMatch?.[1]) {
    try {
      return decodeURIComponent(
        encodedMatch[1].trim().replace(/^["']|["']$/g, "")
      );
    } catch {
      // Continue with regular filename.
    }
  }

  // Supports regular and quoted filenames.
  const normalMatch = contentDisposition.match(
    /filename\s*=\s*"([^"]+)"|filename\s*=\s*([^;]+)/i
  );

  if (normalMatch) {
    return (normalMatch[1] || normalMatch[2])
      ?.trim()
      .replace(/^["']|["']$/g, "");
  }

  return "Master_Export.xlsx";
};

const getErrorMessage = async (error) => {
  const data = error?.response?.data;

  if (data instanceof Blob) {
    try {
      const text = await data.text();
      const parsed = JSON.parse(text);

      return (
        parsed?.message ||
        parsed?.error ||
        parsed?.userMessage ||
        DEFAULT_ERROR
      );
    } catch {
      return DEFAULT_ERROR;
    }
  }

  if (typeof data === "string") {
    try {
      const parsed = JSON.parse(data);

      return (
        parsed?.message ||
        parsed?.error ||
        parsed?.userMessage ||
        data
      );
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
    async ({ apiUrl, method = "GET" } = {}) => {
      if (!apiUrl || exportingRef.current) {
        return;
      }

      exportingRef.current = true;
      setExporting(true);

      try {
        const response = await callApi(
          apiUrl,
          null,
          method,
          "blob",
          undefined,
          {},
          false
        );

        const fileName = getFileName(response?.headers);

        const fileData = response?.data;

        if (
          !fileData ||
          (fileData instanceof Blob && fileData.size === 0) ||
          (fileData instanceof ArrayBuffer && fileData.byteLength === 0)
        ) {
          throw new Error("The backend returned an empty file.");
        }

        // Use the backend-generated filename.
        downloadFile(fileData, "excel", fileName);

        snackbar(
          `${fileName} downloaded successfully.`,
          "success"
        );
      } catch (error) {
        const message = await getErrorMessage(error);
        snackbar(message, "error");
      } finally {
        exportingRef.current = false;
        setExporting(false);
      }
    },
    [callApi, snackbar]
  );

  return {
    exportExcel,
    exporting,
  };
};

export default useDataGridExport;
