
import { useCallback, useState } from "react";
import useApi from "./useApi";
import useCustomSnackbar from "../utils/useCustomSnackbar";

const getFileName = (headers, fallbackName) => {
  const disposition =
    headers?.["content-disposition"] ||
    headers?.["Content-Disposition"];

  if (!disposition) return `${fallbackName}.xlsx`;

  const encodedMatch = disposition.match(/filename\*=UTF-8''([^;]+)/i);
  if (encodedMatch?.[1]) {
    try {
      return decodeURIComponent(encodedMatch[1]);
    } catch {
      // Use normal filename fallback.
    }
  }

  const normalMatch = disposition.match(/filename="?([^";]+)"?/i);

  return normalMatch?.[1] || `${fallbackName}.xlsx`;
};

const getErrorMessage = async (error) => {
  let data = error?.response?.data;

  if (data instanceof Blob) {
    try {
      const text = await data.text();
      const parsed = JSON.parse(text);
      return (
        parsed?.message ||
        parsed?.error ||
        "Unable to download Excel file."
      );
    } catch {
      return "Unable to download Excel file.";
    }
  }

  if (typeof data === "string") {
    try {
      const parsed = JSON.parse(data);
      return parsed?.message || parsed?.error || data;
    } catch {
      return data || "Unable to download Excel file.";
    }
  }

  return (
    error?.message ||
    data?.message ||
    data?.error ||
    "Unable to download Excel file. Please try again."
  );
};

export default function useDataGridExport() {
  const { callApi } = useApi();
  const snackbar = useCustomSnackbar();

  const [exporting, setExporting] = useState(false);

  const exportExcel = useCallback(
    async ({
      apiUrl,
      fileName = "Master_Export",
    }) => {
      if (exporting) return;

      try {
        setExporting(true);

        // No request payload.
        // X-Request-Type is handled by your existing useApi.
        const response = await callApi(
          apiUrl,
          null,
          "GET",
          "blob",
          undefined,
          {},
          false
        );

        const blob = response?.data;

        if (!(blob instanceof Blob) || blob.size === 0) {
          throw new Error("No Excel data available for download.");
        }

        const downloadUrl = window.URL.createObjectURL(blob);
        const link = document.createElement("a");

        link.href = downloadUrl;
        link.download = getFileName(response?.headers, fileName);

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);

        window.URL.revokeObjectURL(downloadUrl);

        snackbar("Excel downloaded successfully.", "success");
      } catch (error) {
        const message = await getErrorMessage(error);
        snackbar(message, "error");
      } finally {
        setExporting(false);
      }
    },
    [callApi, snackbar, exporting]
  );

  return {
    exportExcel,
    exporting,
  };
}



import React from "react";
import {
  Button,
  CircularProgress,
  Tooltip,
} from "@mui/material";
import FileDownloadOutlinedIcon from "@mui/icons-material/FileDownloadOutlined";

export default function DataGridExportButton({
  onExport,
  loading,
}) {
  return (
    <Tooltip title="Download Excel">
      <span>
        <Button
          size="small"
          variant="outlined"
          color="primary"
          startIcon={
            loading ? (
              <CircularProgress size={16} />
            ) : (
              <FileDownloadOutlinedIcon />
            )
          }
          disabled={loading}
          onClick={onExport}
          sx={{
            textTransform: "none",
            fontWeight: 600,
            borderRadius: 2,
          }}
        >
          {loading ? "Exporting..." : "Export Excel"}
        </Button>
      </span>
    </Tooltip>
  );
}


import React, { useCallback } from "react";
import {
  GridToolbarContainer,
} from "@mui/x-data-grid";

import DataGridExportButton from "./DataGridExportButton";
import useDataGridExport from "../../hooks/useDataGridExport";

export default function CustomClientDataGridToolbar({
  exportConfig,
}) {
  const { exportExcel, exporting } = useDataGridExport();

  const handleExport = useCallback(() => {
    exportExcel(exportConfig);
  }, [exportExcel, exportConfig]);

  return (
    <GridToolbarContainer
      sx={{
        display: "flex",
        justifyContent: "flex-end",
        alignItems: "center",
        p: 1,
      }}
    >
      <DataGridExportButton
        onExport={handleExport}
        loading={exporting}
      />
    </GridToolbarContainer>
  );
}




import React, { useCallback } from "react";
import {
  GridToolbarContainer,
} from "@mui/x-data-grid";

import DataGridExportButton from "./DataGridExportButton";
import useDataGridExport from "../../hooks/useDataGridExport";

export default function CustomServerDataGridToolbar({
  exportConfig,
}) {
  const { exportExcel, exporting } = useDataGridExport();

  const handleExport = useCallback(() => {
    exportExcel(exportConfig);
  }, [exportExcel, exportConfig]);

  return (
    <GridToolbarContainer
      sx={{
        display: "flex",
        justifyContent: "flex-end",
        alignItems: "center",
        p: 1,
      }}
    >
      <DataGridExportButton
        onExport={handleExport}
        loading={exporting}
      />
    </GridToolbarContainer>
  );
}


export const MASTER_EXPORT_API =
  "/CM/common-master/export-excel"; // Use the endpoint agreed with BE


<DataGrid
  rows={rows}
  columns={filteredColumns}
  getRowId={(row) => row.cglNumber}
  showToolbar
  loading={loading}

  rowHeight={45}

  paginationMode="server"
  sortingMode="server"
  filterMode="server"

  rowCount={rowCount}

  paginationModel={paginationModel}
  onPaginationModelChange={setPaginationModel}

  sortModel={sortModel}
  onSortModelChange={setSortModel}

  filterModel={filterModel}
  onFilterModelChange={setFilterModel}

  pageSizeOptions={[10, 20, 50, 100]}
  disableRowSelectionOnClick

  slots={{
    noRowsOverlay: CustomNoRowsOverlay,
    toolbar: CustomServerDataGridToolbar,
  }}

  slotProps={{
    toolbar: {
      exportConfig: {
        apiUrl: MASTER_EXPORT_API,
        fileName: "CGL_Master",
      },
    },
  }}

  sx={{
    width: "100%",
    "& .MuiDataGrid-columnHeaders": {
      backgroundColor: "#f5f5f5 !important",
      fontWeight: 700,
      borderBottom: "2px solid rgba(88, 70, 159, 0.2)",
      position: "sticky",
      top: 0,
      zIndex: 1,
    },
  }}
/>



<CircleMasterDataGrid
  loading={loading}
  rows={rows}
  columns={columns}
  showToolbar
  disableRowSelectionOnClick
  getRowId={(row) => row.circleCode}
  pageSizeOptions={[5, 10, 25, 50]}

  initialState={{
    pagination: {
      paginationModel: { pageSize: 10, page: 0 },
    },
    sorting: {
      sortModel: [{ field: "circleCode", sort: "asc" }],
    },
  }}

  slots={{
    noRowsOverlay: CustomNoRowsOverlay,
    toolbar: CustomClientDataGridToolbar,
  }}

  slotProps={{
    toolbar: {
      exportConfig: {
        apiUrl: MASTER_EXPORT_API,
        fileName: "Circle_Master",
      },
    },
  }}

  sx={{
    height: "100%",
    width: "100%",
  }}
/>


<DataGrid
  loading={loading}
  rows={rows}
  columns={columns}
  showToolbar
  disableRowSelectionOnClick
  getRowId={(row) => row.currencyCode}
  pageSizeOptions={[5, 10, 25, 50]}

  initialState={{
    pagination: {
      paginationModel: { pageSize: 10, page: 0 },
    },
    sorting: {
      sortModel: [{ field: "currencyCode", sort: "asc" }],
    },
  }}

  slots={{
    noRowsOverlay: CustomNoRowsOverlay,
    toolbar: CustomClientDataGridToolbar,
  }}

  slotProps={{
    toolbar: {
      exportConfig: {
        apiUrl: MASTER_EXPORT_API,
        fileName: "Currency_Master",
      },
    },
  }}
/>


