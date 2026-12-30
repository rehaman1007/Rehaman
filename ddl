
import { alpha } from "@mui/material/styles";

const toolbarStyles = {
  toolbar: {
    width: "100%",
    minHeight: "auto",
    padding: { xs: "10px", sm: "12px 16px" },
    display: "flex",
    flexDirection: "column",
    alignItems: "stretch",
    gap: 1.5,
    borderBottom: "1px solid",
    borderColor: "divider",
    backgroundColor: "background.paper",
    boxSizing: "border-box",
  },

  topRow: {
    display: "flex",
    alignItems: "center",
    justifyContent: "space-between",
    flexWrap: "wrap",
    gap: 1.5,
    width: "100%",
  },

  searchContainer: {
    flex: "1 1 220px",
    minWidth: { xs: "100%", sm: "200px", md: "240px" },
    maxWidth: { xs: "100%", md: "380px" },
  },

  searchField: {
    width: "100%",
    "& .MuiOutlinedInput-root": {
      height: 38,
      borderRadius: "9px",
      backgroundColor: "action.hover",
      fontSize: "0.85rem",
      "& fieldset": {
        borderColor: "transparent",
      },
      "&:hover fieldset": {
        borderColor: "divider",
      },
      "&.Mui-focused fieldset": {
        borderColor: "primary.main",
      },
    },
  },

  actions: {
    display: "flex",
    alignItems: "center",
    justifyContent: { xs: "flex-start", sm: "flex-end" },
    flexWrap: "wrap",
    gap: 0.75,
    width: { xs: "100%", sm: "auto" },
  },

  actionButton: {
    minWidth: 36,
    height: 36,
    borderRadius: "9px",
    textTransform: "none",
    fontSize: "0.8rem",
    fontWeight: 600,
    gap: 0.75,
    padding: "0 10px",
    whiteSpace: "nowrap",
    "&:hover": {
      backgroundColor: (theme) =>
        alpha(theme.palette.primary.main, 0.08),
    },
  },

  actionIconButton: {
    width: 36,
    height: 36,
    borderRadius: "9px",
    color: "text.secondary",
    "&:hover": {
      color: "primary.main",
      backgroundColor: "action.hover",
    },
  },

  activeFilters: {
    display: "flex",
    alignItems: "center",
    flexWrap: "wrap",
    gap: 0.75,
    width: "100%",
  },

  activeFilterChip: {
    height: 24,
    fontSize: "0.7rem",
    fontWeight: 600,
  },

  menuPaper: {
    minWidth: 210,
    maxWidth: "calc(100vw - 24px)",
    maxHeight: 420,
    borderRadius: "12px",
    boxShadow: "0px 8px 30px rgba(0,0,0,0.12)",
    backgroundImage: "none",
  },

  columnMenuPaper: {
    width: 280,
    maxWidth: "calc(100vw - 24px)",
    borderRadius: "12px",
    overflow: "hidden",
  },

  menuHeader: {
    padding: "12px 14px",
    borderBottom: "1px solid",
    borderColor: "divider",
  },

  menuSearch: {
    "& .MuiOutlinedInput-root": {
      height: 36,
      borderRadius: "8px",
      fontSize: "0.8rem",
    },
  },

  menuContent: {
    padding: "8px 12px",
    maxHeight: 260,
    overflowY: "auto",
  },

  menuFooter: {
    padding: "8px 12px",
    borderTop: "1px solid",
    borderColor: "divider",
    display: "flex",
    justifyContent: "space-between",
    gap: 1,
  },

  menuItem: {
    minHeight: 38,
    borderRadius: "7px",
    fontSize: "0.82rem",
    gap: 1.5,
    "& .MuiListItemIcon-root": {
      minWidth: 30,
      color: "text.secondary",
    },
  },

  columnItem: {
    display: "flex",
    alignItems: "center",
    width: "100%",
    minHeight: 34,
    "& .MuiFormControlLabel-label": {
      fontSize: "0.8rem",
    },
  },

  resetButton: {
    fontSize: "0.78rem",
    fontWeight: 600,
    textTransform: "none",
  },

  mobileActionLabel: {
    display: { xs: "none", sm: "inline" },
  },
};

export default toolbarStyles;




======

import { useEffect, useState } from "react";
import { useGridApiContext } from "@mui/x-data-grid";
import { InputAdornment, TextField } from "@mui/material";
import SearchOutlinedIcon from "@mui/icons-material/SearchOutlined";
import ClearOutlinedIcon from "@mui/icons-material/ClearOutlined";
import IconButton from "@mui/material/IconButton";
import toolbarStyles from "./DataGridToolbarStyles";

const DataGridQuickSearch = () => {
  const apiRef = useGridApiContext();
  const [searchValue, setSearchValue] = useState("");

  useEffect(() => {
    const filterModel = apiRef.current.getFilterModel();
    setSearchValue(
      (filterModel.quickFilterValues || []).join(" ")
    );
  }, [apiRef]);

  useEffect(() => {
    const timeout = setTimeout(() => {
      const filterModel = apiRef.current.getFilterModel();

      apiRef.current.setFilterModel({
        ...filterModel,
        quickFilterValues: searchValue.trim()
          ? searchValue.trim().split(/\s+/)
          : [],
      });
    }, 300);

    return () => clearTimeout(timeout);
  }, [searchValue, apiRef]);

  const handleClear = () => {
    setSearchValue("");
  };

  return (
    <TextField
      size="small"
      value={searchValue}
      onChange={(event) => setSearchValue(event.target.value)}
      placeholder="Search all columns..."
      aria-label="Search all columns"
      sx={toolbarStyles.searchField}
      InputProps={{
        startAdornment: (
          <InputAdornment position="start">
            <SearchOutlinedIcon
              fontSize="small"
              color="action"
            />
          </InputAdornment>
        ),
        endAdornment: searchValue && (
          <InputAdornment position="end">
            <IconButton
              size="small"
              onClick={handleClear}
              aria-label="Clear search"
            >
              <ClearOutlinedIcon fontSize="small" />
            </IconButton>
          </InputAdornment>
        ),
      }}
    />
  );
};

export default DataGridQuickSearch;

========

import { useState } from "react";
import {
  Badge,
  Button,
  Menu,
  MenuItem,
  Typography,
  Tooltip,
} from "@mui/material";
import { useGridApiContext } from "@mui/x-data-grid";
import FilterAltOutlinedIcon from "@mui/icons-material/FilterAltOutlined";
import DeleteOutlineOutlinedIcon from "@mui/icons-material/DeleteOutlineOutlined";
import toolbarStyles from "./DataGridToolbarStyles";

const DataGridFilterMenu = () => {
  const apiRef = useGridApiContext();
  const [anchorEl, setAnchorEl] = useState(null);

  const filterModel = apiRef.current.getFilterModel();

  const activeFilterCount =
    (filterModel.items || []).filter(
      (item) => item.field && item.operator
    ).length +
    (filterModel.quickFilterValues || []).length;

  const handleOpen = (event) => {
    setAnchorEl(event.currentTarget);
  };

  const handleClose = () => {
    setAnchorEl(null);
  };

  const handleShowFilters = () => {
    handleClose();
    apiRef.current.showFilterPanel();
  };

  const handleClearFilters = () => {
    apiRef.current.setFilterModel({
      items: [],
      quickFilterValues: [],
    });
    handleClose();
  };

  return (
    <>
      <Tooltip title="Filter data">
        <Button
          onClick={handleOpen}
          sx={toolbarStyles.actionButton}
          color="inherit"
          startIcon={
            <Badge
              badgeContent={activeFilterCount}
              color="primary"
              invisible={!activeFilterCount}
            >
              <FilterAltOutlinedIcon fontSize="small" />
            </Badge>
          }
        >
          <span>Filters</span>
        </Button>
      </Tooltip>

      <Menu
        anchorEl={anchorEl}
        open={Boolean(anchorEl)}
        onClose={handleClose}
        PaperProps={{
          sx: toolbarStyles.menuPaper,
        }}
        anchorOrigin={{
          vertical: "bottom",
          horizontal: "left",
        }}
        transformOrigin={{
          vertical: "top",
          horizontal: "left",
        }}
      >
        <MenuItem
          onClick={handleShowFilters}
          sx={toolbarStyles.menuItem}
        >
          <FilterAltOutlinedIcon fontSize="small" />
          <Typography variant="body2">
            Open filter panel
          </Typography>
        </MenuItem>

        <MenuItem
          onClick={handleClearFilters}
          disabled={!activeFilterCount}
          sx={toolbarStyles.menuItem}
        >
          <DeleteOutlineOutlinedIcon fontSize="small" />
          <Typography variant="body2">
            Clear all filters
          </Typography>
        </MenuItem>
      </Menu>
    </>
  );
};

export default DataGridFilterMenu;
===========


import { useState } from "react";
import {
  Box,
  Button,
  Checkbox,
  Divider,
  FormControlLabel,
  IconButton,
  InputAdornment,
  Menu,
  TextField,
  Tooltip,
  Typography,
} from "@mui/material";
import { useGridApiContext } from "@mui/x-data-grid";
import ViewColumnOutlinedIcon from "@mui/icons-material/ViewColumnOutlined";
import SearchOutlinedIcon from "@mui/icons-material/SearchOutlined";
import CloseOutlinedIcon from "@mui/icons-material/CloseOutlined";
import toolbarStyles from "./DataGridToolbarStyles";

const DataGridColumnMenu = () => {
  const apiRef = useGridApiContext();

  const [anchorEl, setAnchorEl] = useState(null);
  const [search, setSearch] = useState("");
  const [refresh, setRefresh] = useState(0);

  const columns = apiRef.current
    .getAllColumns()
    .filter((column) => column.hideable !== false);

  const visibilityModel =
    apiRef.current.getColumnVisibilityModel();

  const visibleCount = columns.filter(
    (column) => visibilityModel[column.field] !== false
  ).length;

  const filteredColumns = columns.filter((column) =>
    (column.headerName || column.field)
      .toLowerCase()
      .includes(search.toLowerCase())
  );

  const handleOpen = (event) => {
    setAnchorEl(event.currentTarget);
    setSearch("");
    setRefresh((previous) => previous + 1);
  };

  const handleClose = () => {
    setAnchorEl(null);
    setSearch("");
  };

  const handleToggleColumn = (field, visible) => {
    apiRef.current.setColumnVisibility(field, visible);
    setRefresh((previous) => previous + 1);
  };

  const handleShowAll = () => {
    columns.forEach((column) => {
      apiRef.current.setColumnVisibility(column.field, true);
    });
    setRefresh((previous) => previous + 1);
  };

  const handleHideAll = () => {
    columns.forEach((column) => {
      apiRef.current.setColumnVisibility(column.field, false);
    });
    setRefresh((previous) => previous + 1);
  };

  return (
    <>
      <Tooltip title="Manage visible columns">
        <Button
          onClick={handleOpen}
          color="inherit"
          sx={toolbarStyles.actionButton}
          startIcon={<ViewColumnOutlinedIcon fontSize="small" />}
        >
          Columns
        </Button>
      </Tooltip>

      <Menu
        anchorEl={anchorEl}
        open={Boolean(anchorEl)}
        onClose={handleClose}
        PaperProps={{
          sx: toolbarStyles.columnMenuPaper,
        }}
        anchorOrigin={{
          vertical: "bottom",
          horizontal: "left",
        }}
      >
        <Box sx={toolbarStyles.menuHeader}>
          <Box
            display="flex"
            alignItems="center"
            justifyContent="space-between"
            mb={1}
          >
            <Typography fontWeight={700} fontSize="0.9rem">
              Manage columns
            </Typography>

            <IconButton
              size="small"
              onClick={handleClose}
              aria-label="Close columns menu"
            >
              <CloseOutlinedIcon fontSize="small" />
            </IconButton>
          </Box>

          <TextField
            fullWidth
            size="small"
            value={search}
            placeholder="Search columns..."
            onChange={(event) => setSearch(event.target.value)}
            sx={toolbarStyles.menuSearch}
            InputProps={{
              startAdornment: (
                <InputAdornment position="start">
                  <SearchOutlinedIcon fontSize="small" />
                </InputAdornment>
              ),
            }}
          />

          <Typography
            color="text.secondary"
            fontSize="0.72rem"
            mt={1}
          >
            {visibleCount} of {columns.length} columns visible
          </Typography>
        </Box>

        <Box sx={toolbarStyles.menuContent}>
          {filteredColumns.map((column) => (
            <FormControlLabel
              key={column.field}
              sx={toolbarStyles.columnItem}
              control={
                <Checkbox
                  size="small"
                  checked={visibilityModel[column.field] !== false}
                  onChange={(event) =>
                    handleToggleColumn(
                      column.field,
                      event.target.checked
                    )
                  }
                />
              }
              label={column.headerName || column.field}
            />
          ))}

          {!filteredColumns.length && (
            <Typography
              color="text.secondary"
              textAlign="center"
              py={2}
              fontSize="0.8rem"
            >
              No matching columns found
            </Typography>
          )}
        </Box>

        <Divider />

        <Box sx={toolbarStyles.menuFooter}>
          <Button
            size="small"
            onClick={handleShowAll}
            sx={toolbarStyles.resetButton}
          >
            Show all
          </Button>

          <Button
            size="small"
            onClick={handleHideAll}
            sx={toolbarStyles.resetButton}
          >
            Hide all
          </Button>
        </Box>
      </Menu>
    </>
  );
};

export default DataGridColumnMenu;


=======


import { useState } from "react";
import {
  Button,
  Menu,
  MenuItem,
  ListItemIcon,
  ListItemText,
  Tooltip,
} from "@mui/material";
import { useGridApiContext } from "@mui/x-data-grid";
import DensitySmallOutlinedIcon from "@mui/icons-material/DensitySmallOutlined";
import DensityMediumOutlinedIcon from "@mui/icons-material/DensityMediumOutlined";
import DensityLargeOutlinedIcon from "@mui/icons-material/DensityLargeOutlined";
import CheckOutlinedIcon from "@mui/icons-material/CheckOutlined";
import toolbarStyles from "./DataGridToolbarStyles";

const densityOptions = [
  {
    value: "compact",
    label: "Compact",
    icon: <DensitySmallOutlinedIcon fontSize="small" />,
  },
  {
    value: "standard",
    label: "Standard",
    icon: <DensityMediumOutlinedIcon fontSize="small" />,
  },
  {
    value: "comfortable",
    label: "Comfortable",
    icon: <DensityLargeOutlinedIcon fontSize="small" />,
  },
];

const DataGridDensityMenu = () => {
  const apiRef = useGridApiContext();

  const [anchorEl, setAnchorEl] = useState(null);
  const [density, setDensity] = useState(
    apiRef.current.getDensity()
  );

  const handleOpen = (event) => {
    setDensity(apiRef.current.getDensity());
    setAnchorEl(event.currentTarget);
  };

  const handleClose = () => {
    setAnchorEl(null);
  };

  const handleDensityChange = (value) => {
    apiRef.current.setDensity(value);
    setDensity(value);
    handleClose();
  };

  return (
    <>
      <Tooltip title="Change row density">
        <Button
          onClick={handleOpen}
          color="inherit"
          sx={toolbarStyles.actionButton}
          startIcon={
            <DensityMediumOutlinedIcon fontSize="small" />
          }
        >
          Density
        </Button>
      </Tooltip>

      <Menu
        anchorEl={anchorEl}
        open={Boolean(anchorEl)}
        onClose={handleClose}
        PaperProps={{
          sx: toolbarStyles.menuPaper,
        }}
      >
        {densityOptions.map((option) => (
          <MenuItem
            key={option.value}
            selected={density === option.value}
            onClick={() => handleDensityChange(option.value)}
            sx={toolbarStyles.menuItem}
          >
            <ListItemIcon>{option.icon}</ListItemIcon>

            <ListItemText primary={option.label} />

            {density === option.value && (
              <CheckOutlinedIcon
                color="primary"
                fontSize="small"
              />
            )}
          </MenuItem>
        ))}
      </Menu>
    </>
  );
};

export default DataGridDensityMenu;
========



import { useState } from "react";
import {
  Box,
  Button,
  Tooltip,
  Typography,
} from "@mui/material";
import { Toolbar, useGridApiContext } from "@mui/x-data-grid";

import RestartAltOutlinedIcon from "@mui/icons-material/RestartAltOutlined";

import DataGridQuickSearch from "./DataGridQuickSearch";
import DataGridFilterMenu from "./DataGridFilterMenu";
import DataGridColumnMenu from "./DataGridColumnMenu";
import DataGridDensityMenu from "./DataGridDensityMenu";
import DataGridExportButton from "../DataGridExportButton";

import useDataGridExport from "../../../hooks/useDataGridExport";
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
              startIcon={
                <RestartAltOutlinedIcon fontSize="small" />
              }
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

      <Box
        display="flex"
        alignItems="center"
        justifyContent="space-between"
        flexWrap="wrap"
        gap={1}
      >
        <Typography
          variant="caption"
          color="text.secondary"
        >
          Manage your data using search, filters and column controls.
        </Typography>
      </Box>
    </Toolbar>
  );
};

export default CustomDataGridToolbar;
=======

import { useEffect, useState } from "react";
import {
  gridFilterModelSelector,
  useGridApiContext,
  useGridSelector,
} from "@mui/x-data-grid";
import {
  InputAdornment,
  TextField,
  IconButton,
} from "@mui/material";
import SearchOutlinedIcon from "@mui/icons-material/SearchOutlined";
import ClearOutlinedIcon from "@mui/icons-material/ClearOutlined";
import toolbarStyles from "./DataGridToolbarStyles";

const DataGridQuickSearch = () => {
  const apiRef = useGridApiContext();
  const filterModel = useGridSelector(
    apiRef,
    gridFilterModelSelector
  );

  const [searchValue, setSearchValue] = useState(
    (filterModel.quickFilterValues || []).join(" ")
  );

  useEffect(() => {
    setSearchValue(
      (filterModel.quickFilterValues || []).join(" ")
    );
  }, [filterModel.quickFilterValues]);

  useEffect(() => {
    const timeout = setTimeout(() => {
      const currentModel = apiRef.current.getFilterModel();

      const nextValues = searchValue.trim()
        ? searchValue.trim().split(/\s+/)
        : [];

      if (
        JSON.stringify(currentModel.quickFilterValues || []) !==
        JSON.stringify(nextValues)
      ) {
        apiRef.current.setFilterModel({
          ...currentModel,
          quickFilterValues: nextValues,
        });
      }
    }, 300);

    return () => clearTimeout(timeout);
  }, [searchValue, apiRef]);

  return (
    <TextField
      fullWidth
      size="small"
      value={searchValue}
      onChange={(event) => setSearchValue(event.target.value)}
      placeholder="Search all columns..."
      aria-label="Search all columns"
      sx={toolbarStyles.searchField}
      InputProps={{
        startAdornment: (
          <InputAdornment position="start">
            <SearchOutlinedIcon
              fontSize="small"
              color="action"
            />
          </InputAdornment>
        ),
        endAdornment: searchValue && (
          <InputAdornment position="end">
            <IconButton
              size="small"
              onClick={() => setSearchValue("")}
              aria-label="Clear search"
            >
              <ClearOutlinedIcon fontSize="small" />
            </IconButton>
          </InputAdornment>
        ),
      }}
    />
  );
};

export default DataGridQuickSearch;
========


import {
  Button,
  CircularProgress,
  Tooltip,
} from "@mui/material";
import FileDownloadOutlinedIcon from "@mui/icons-material/FileDownloadOutlined";
import toolbarStyles from "./DataGridToolbar/DataGridToolbarStyles";

const DataGridExportButton = ({
  exporting = false,
  onClick,
}) => {
  return (
    <Tooltip title="Download Excel file">
      <span>
        <Button
          variant="contained"
          color="primary"
          size="small"
          disabled={exporting}
          onClick={onClick}
          startIcon={
            exporting ? (
              <CircularProgress size={15} color="inherit" />
            ) : (
              <FileDownloadOutlinedIcon fontSize="small" />
            )
          }
          sx={{
            ...toolbarStyles.actionButton,
            color: "primary.contrastText",
            backgroundColor: "primary.main",
            padding: "0 14px",
            "&:hover": {
              backgroundColor: "primary.dark",
            },
            "&.Mui-disabled": {
              color: "action.disabled",
            },
          }}
        >
          {exporting ? "Exporting..." : "Export Excel"}
        </Button>
      </span>
    </Tooltip>
  );
};

export default DataGridExportButton;
======

import { useCallback, useRef, useState } from "react";
import useApi from "./useApi";
import useCustomSnackbar from "../utils/useCustomSnackbar";

const DEFAULT_ERROR =
  "Unable to download the Excel file. Please try again.";

const getFileName = (headers, fallbackName) => {
  const disposition =
    headers?.["content-disposition"] ||
    headers?.["Content-Disposition"];

  if (!disposition) {
    return `${fallbackName}.xlsx`;
  }

  const encodedMatch = disposition.match(
    /filename\*=UTF-8''([^;]+)/i
  );

  if (encodedMatch?.[1]) {
    try {
      return decodeURIComponent(encodedMatch[1]);
    } catch {
      // Fall through to regular filename.
    }
  }

  const normalMatch = disposition.match(
    /filename="?([^";]+)"?/i
  );

  return normalMatch?.[1] || `${fallbackName}.xlsx`;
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
    async ({
      apiUrl,
      fileName = "Master_Export",
      method = "GET",
    }) => {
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
          false
        );

        const blob = response?.data;

        if (!(blob instanceof Blob) || blob.size === 0) {
          throw new Error(
            "No Excel data is available for the selected request."
          );
        }

        downloadUrl = window.URL.createObjectURL(blob);

        const link = document.createElement("a");

        link.href = downloadUrl;
        link.download = getFileName(
          response?.headers,
          fileName
        );

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);

        snackbar(
          "Excel file downloaded successfully.",
          "success"
        );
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
    [callApi, snackbar]
  );

  return {
    exportExcel,
    exporting,
  };
};

export default useDataGridExport;




