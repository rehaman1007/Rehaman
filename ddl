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
