
import { useCallback, useEffect, useState } from "react";
import { Box, Button, Tooltip } from "@mui/material";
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
  const [isModified, setIsModified] = useState(false);

  const checkGridModified = useCallback(() => {
    const filterModel = apiRef.current.state.filter.filterModel;
    const columnVisibilityModel =
      apiRef.current.state.columns.columnVisibilityModel;
    const density = apiRef.current.state.density;

    const hasFilters =
      (filterModel.items || []).some(
        (item) => item.field && item.operator && item.value !== undefined
      ) || (filterModel.quickFilterValues || []).length > 0;

    const hasHiddenColumns = Object.values(
      columnVisibilityModel || {}
    ).some((visible) => visible === false);

    const hasModifiedDensity = density !== "standard";

    setIsModified(
      hasFilters || hasHiddenColumns || hasModifiedDensity
    );
  }, [apiRef]);

  useEffect(() => {
    const events = [
      "filterModelChange",
      "columnVisibilityModelChange",
      "densityChange",
    ];

    const unsubscribers = events.map((event) =>
      apiRef.current.subscribeEvent(event, checkGridModified)
    );

    checkGridModified();

    return () => {
      unsubscribers.forEach((unsubscribe) => unsubscribe());
    };
  }, [apiRef, checkGridModified]);

  const handleReset = () => {
    apiRef.current.setFilterModel({
      items: [],
      quickFilterValues: [],
    });

    apiRef.current.setColumnVisibilityModel({});

    apiRef.current.setDensity("standard");

    setResetKey((previous) => previous + 1);

    setIsModified(false);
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

          {isModified && (
            <Tooltip title="Reset grid preferences">
              <Button
                onClick={handleReset}
                color="inherit"
                sx={toolbarStyles.actionButton}
                startIcon={
                  <RestartAltOutlinedIcon fontSize="small" />
                }
              >
                Reset
              </Button>
            </Tooltip>
          )}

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
