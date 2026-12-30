import { useState } from "react";
import { Box, Button, Tooltip, Typography } from "@mui/material";
import { Toolbar, useGridApiContext } from "@mui/x-data-grid";

import RestartAltOutlinedIcon from "@mui/icons-material/RestartAltOutlined";

import DataGridQuickSearch from "./DataGridQuickSearch";
import DataGridFilterMenu from "./DataGridFilterMenu";
import DataGridColumnMenu from "./DataGridColumnMenu";
import DataGridDensityMenu from "./DataGridDensityMenu";
import DataGridExportButton from "./DataGridExportButton";

import useDataGridExport from "../../hooks/useDataGridExport";
import toolbarStyles from "./DataGridToolbarStyles";

const CustomDataGridToolbar = ({ exportConfig }) => {
  const apiRef = useGridApiContext();

  const { exportExcel, exporting } = useDataGridExport();

  const [resetKey, setResetKey] = useState(0);

  const handleReset = () => {
    // Clear column filters and quick search.
    apiRef.current.setFilterModel({
      items: [],
      quickFilterValues: [],
    });

    // Restore all hideable columns.
    apiRef.current.setColumnVisibilityModel({});

    // Restore default density.
    apiRef.current.setDensity("standard");

    // Refresh quick search component.
    setResetKey((previous) => previous + 1);
  };

  return (
    <Toolbar sx={toolbarStyles.toolbar}>
      <Box sx={toolbarStyles.topRow}>
        <Box sx={toolbarStyles.searchContainer}>
          <DataGridQuickSearch key={resetKey} />
        </Box>

        <Box sx={toolbarStyles.actions}>
          <DataGridFilterMenu />

          <DataGridColumnMenu />

          <DataGridDensityMenu />

          <Tooltip title="Reset grid preferences">
            <Button
              onClick={handleReset}
              color="inherit"
              sx={toolbarStyles.actionButton}
              startIcon={<RestartAltOutlinedIcon fontSize="small" />}
            >
              Reset
            </Button>
          </Tooltip>

          <DataGridExportButton
            exporting={exporting}
            onClick={() => exportExcel(exportConfig)}
          />
        </Box>
      </Box>
    </Toolbar>
  );
};

export default CustomDataGridToolbar;


import { useCallback, useRef, useState } from "react";
import useApi from "./useApi";
import useCustomSnackbar from "../utils/useCustomSnackbar";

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
    async ({ apiUrl, fileName = "Master_Export", method = "GET" }) => {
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

        const blob = response?.data;

        if (!(blob instanceof Blob) || blob.size === 0) {
          throw new Error(
            "No Excel data is available for the selected request.",
          );
        }

        downloadUrl = window.URL.createObjectURL(blob);

        const link = document.createElement("a");

        link.href = downloadUrl;
        link.download = getFileName(response?.headers, fileName);

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);

        snackbar("Excel file downloaded successfully.", "success");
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
