import React, {
  useEffect,
  useState,
  useCallback,
  useMemo,
  useRef,
} from "react";
import { Box, Fab, IconButton, Tooltip, Typography } from "@mui/material";
import AddIcon from "@mui/icons-material/Add";
import { DataGrid } from "@mui/x-data-grid";
import OnlinePredictionIcon from "@mui/icons-material/OnlinePrediction";
import EditIcon from "@mui/icons-material/Edit";
import useApi from "../../hooks/useApi";
import useCustomSnackbar from "../../utils/useCustomSnackbar";
import CustomChip from "../../utils/CustomChip";
import CGLDialog from "./CGLDialog";
import TrendingUpIcon from "@mui/icons-material/TrendingUp";
import TrendingDownIcon from "@mui/icons-material/TrendingDown";
import BookmarkAddedIcon from "@mui/icons-material/BookmarkAdded";
import BookmarkRemoveIcon from "@mui/icons-material/BookmarkRemove";
import DatasetIcon from "@mui/icons-material/Dataset";
import AccountBalanceWalletIcon from "@mui/icons-material/AccountBalanceWallet";
import GppGoodIcon from "@mui/icons-material/GppGood";
import GppBadIcon from "@mui/icons-material/GppBad";
import NoteIcon from "@mui/icons-material/Note";
import CheckCircleIcon from "@mui/icons-material/CheckCircle";
import CancelIcon from "@mui/icons-material/Cancel";
import { useSelector } from "react-redux";
import { getPermissions } from "../../utils/CommonUtilities";
import ErrorOutlineIcon from "@mui/icons-material/ErrorOutline";
import styled from "@emotion/styled";
import { lighten } from "@mui/system";
import { GridFooterContainer, GridPagination } from "@mui/x-data-grid";
import CustomDataGridToolbar from "../../utils/CustomDataGridToolbar";

/* ================= CONSTANTS ================= */

const ACCOUNT_CLASSIFICATIONS = [
  {
    value: "A",
    label: "Asset",
    icon: <DatasetIcon fontSize="small" />,
  },
  {
    value: "L",
    label: "Liability",
    icon: <AccountBalanceWalletIcon fontSize="small" />,
  },
  { value: "I", label: "Income", icon: <TrendingUpIcon fontSize="small" /> },
  { value: "E", label: "Expense", icon: <TrendingDownIcon fontSize="small" /> },
  { value: "M", label: "Memo A/c", icon: <NoteIcon fontSize="small" /> },
];

const OverlayBox = styled(Box)(() => ({
  display: "flex",
  flexDirection: "column",
  height: "100%",
  justifyContent: "center",
  alignItems: "center",
}));

const CustomNoRowsOverlay = () => (
  <OverlayBox>
    <ErrorOutlineIcon fontSize="large" />
    <Typography fontSize="1.1rem">No data to display yet</Typography>
  </OverlayBox>
);

export const FabStyle = styled(Fab)(({ theme }) => ({
  width: 48,
  height: 48,
  minWidth: 48,
  minHeight: 48,

  padding: 0,
  margin: 0,

  position: "absolute",
  right: 0,
  top: 0,

  display: "flex",
  alignItems: "center",
  justifyContent: "center",

  borderRadius: "50%",
  overflow: "hidden",

  flexShrink: 0,
  boxSizing: "border-box",

  backgroundColor: theme.palette.primary.main,

  border: "none",
  boxShadow: "none",

  transition: "width 0.3s ease, min-width 0.3s ease, border-radius 0.3s ease",

  // -----------------------------------------
  // DARK PURPLE PLUS CIRCLE
  // -----------------------------------------
  "&::after": {
    content: '""',

    position: "absolute",

    right: 0,
    top: "50%",

    width: 48,
    height: 48,

    borderRadius: "50%",

    backgroundColor: theme.palette.primary.main,

    transform: "translateY(-50%)",

    zIndex: 3,

    pointerEvents: "none",
  },

  // -----------------------------------------
  // PLUS ICON
  // -----------------------------------------
  "& .MuiSvgIcon-root": {
    position: "absolute",

    right: 12,
    top: "50%",

    width: 24,
    height: 24,

    minWidth: 24,
    minHeight: 24,

    margin: 0,

    color: "#ffffff",

    transform: "translateY(-50%)",

    zIndex: 4,

    flexShrink: 0,

    pointerEvents: "none",
  },

  // -----------------------------------------
  // CREATE SEGMENT TEXT
  // -----------------------------------------
  "& .create-circle-text": {
    position: "relative",

    left: "auto",
    right: "auto",

    top: "auto",

    height: 48,

    display: "flex",
    alignItems: "center",

    opacity: 0,

    margin: 0,
    padding: "0 64px 0 16px",

    whiteSpace: "nowrap",
    overflow: "visible",

    color: "#ffffff",

    fontSize: "14px",
    fontWeight: 500,

    lineHeight: 1,

    zIndex: 2,

    transition: "opacity 0.2s ease",

    pointerEvents: "none",
  },

  ".fab-hover-area:hover &": {
    width: "max-content",

    minWidth: 48,

    height: 48,

    borderRadius: "24px",
    padding: 0,
    backgroundImage: `linear-gradient(
      to right,
      ${theme.palette.primary.main} 0%,
      ${lighten(theme.palette.primary.main, 0.08)} 30%,
      ${lighten(theme.palette.primary.main, 0.18)} 60%,
      ${lighten(theme.palette.primary.main, 0.3)} 100%
    ) !important`,

    border: "none",

    boxShadow: ` inset 0 0 0 2px ${theme.palette.primary.main}`,

    justifyContent: "flex-start",
  },

  ".fab-hover-area:hover & .create-circle-text": {
    opacity: 1,
  },
}));

/* ================= COMPONENT ================= */

export default function CGLMasterTab() {
  const selectedMenuItem = useSelector((s) => s.menus.selectedMenuItem);
  const requestType = selectedMenuItem?.requestType || "";
  const permissions = getPermissions(selectedMenuItem);

  const { callApi } = useApi();
  const snackbar = useCustomSnackbar();

  const [rows, setRows] = useState([]);
  const [rowCount, setRowCount] = useState(0);
  const [loading, setLoading] = useState(false);

  const [openDialog, setOpenDialog] = useState(false);
  const [editRow, setEditRow] = useState(null);

  /* ===== SERVER GRID STATE ===== */

  const [paginationModel, setPaginationModel] = useState({
    page: 0,
    pageSize: 20,
  });

  const [sortModel, setSortModel] = useState([]);
  const [filterModel, setFilterModel] = useState({ items: [] });

  /* ===== REFS TO PREVENT DOUBLE CALLS ===== */

  const lastFilterRef = useRef("");
  const lastQueryRef = useRef("");

  /* ================= FETCH DATA ================= */

  const fetchRows = useCallback(async () => {
    if (!requestType) return;

    const sortField = sortModel[0]?.field;
    const sortOrder = sortModel[0]?.sort;

    const filters = filterModel.items
      .filter(
        (f) =>
          f.operator &&
          f.value !== undefined &&
          f.value !== null &&
          f.value !== "",
      )
      .map((f) => ({
        field: f.field,
        operator: f.operator,
        value: f.value,
      }));

    const querySignature = JSON.stringify({
      page: paginationModel.page,
      size: paginationModel.pageSize,
      sortField,
      sortOrder,
      filters,
    });

    // PREVENT DUPLICATE API CALL
    if (lastQueryRef.current === querySignature) return;
    lastQueryRef.current = querySignature;

    try {
      setLoading(true);
      const payload = {
        // requestType,
        page: paginationModel.page,
        size: paginationModel.pageSize,
        sortField: sortField || "cglNumber",
        sortOrder: sortOrder || "asc",
        filters,
      };
      const resp = await callApi("/CM/common-master/cgls", payload, "POST");

      setRows(resp?.data?.data || []);
      setRowCount(resp?.data?.totalElements || 0);
    } catch (err) {
      snackbar(err?.message || "Failed to load CGLs", "error");
      setRows([]);
      setRowCount(0);
    } finally {
      setLoading(false);
    }
  }, [callApi, requestType, snackbar, paginationModel, sortModel, filterModel]);

  /* ================= EFFECTS ================= */

  // Main fetch
  useEffect(() => {
    fetchRows();
  }, [fetchRows]);

  // Reset page ONLY when filter meaningfully changes
  useEffect(() => {
    const current = JSON.stringify(filterModel.items || []);
    if (current === lastFilterRef.current) return;

    lastFilterRef.current = current;

    setPaginationModel((p) => (p.page === 0 ? p : { ...p, page: 0 }));
  }, [filterModel]);

  /* ================= DIALOG ================= */

  const handleOpenCreate = () => {
    setEditRow(null);
    setOpenDialog(true);
  };

  const handleOpenEdit = (row) => {
    setEditRow(row);
    setOpenDialog(true);
  };

  const handleSaved = () => {
    setOpenDialog(false);
    setEditRow(null);
    lastQueryRef.current = ""; // force reload
    fetchRows();
  };

  /* ================= COLUMNS ================= */

  const columns = useMemo(
    () => [
      // { field: "cglNumber", headerName: "CGL Code", flex: 1 },
      {
        field: "cglNumber",
        headerName: "CGL Code",
        flex: 1,
        minWidth: 150,
        renderCell: (params) => <Box>{params.value}</Box>,
      },

      {
        field: "description",
        headerName: "Description",
        flex: 2,
        minWidth: 300,
      },

      {
        field: "acClassification",
        headerName: "Account Classification",
        flex: 1.2,
        minWidth: 210,
        type: "singleSelect",
        valueOptions: ACCOUNT_CLASSIFICATIONS.map((a) => ({
          value: a.value, // A, L, I, E, M
          label: a.label,
        })),
        renderCell: (params) => {
          const found = ACCOUNT_CLASSIFICATIONS.find(
            (x) => x.value === params.value,
          );
          return (
            <CustomChip
              label={found?.label}
              icon={found?.icon}
              variant="outlined"
              size="sm"
            />
          );
        },
      },

      {
        field: "balCompare",
        headerName: "Balance Compare",
        flex: 1,
        minWidth: 150,
        headerAlign: "center",
        align: "center",
        filterable: false,
        sortable: false,
        disableColumnMenu: true,
        renderCell: (params) => (
          <CustomChip
            size="sm"
            variant="outlined"
            icon={
              params.row.balCompare ? (
                <BookmarkAddedIcon />
              ) : (
                <BookmarkRemoveIcon />
              )
            }
            label={params.row.balCompare ? "Include" : "Exclude"}
            row={params.row}
          />
        ),
      },

      {
        field: "manualPosting",
        headerName: "Manual Posting",
        flex: 1,
        minWidth: 150,
        headerAlign: "center",
        align: "center",
        filterable: false,
        sortable: false,
        disableColumnMenu: true,
        renderCell: (params) => (
          <CustomChip
            size="sm"
            variant="outlined"
            icon={params.row.manualPosting ? <GppGoodIcon /> : <GppBadIcon />}
            label={params.row.manualPosting ? "Allowed" : "Not Allowed"}
            row={params.row}
          />
        ),
      },
      {
        field: "balFwd",
        headerName: "Balance Forward",
        flex: 1,
        minWidth: 150,
        headerAlign: "center",
        align: "center",
        filterable: false,
        sortable: false,
        disableColumnMenu: true,
        renderCell: (params) => (
          <CustomChip
            size="sm"
            variant="outlined"
            icon={params.row.balFwd ? <CheckCircleIcon /> : <CancelIcon />}
            label={params.row.balFwd ? "Yes" : "No"}
            row={params.row}
          />
        ),
      },

      {
        field: "status",
        headerName: "Status",
        flex: 0.7,
        minWidth: 150,
        headerAlign: "center",
        align: "center",
        type: "singleSelect",
        // sortable: false,
        valueOptions: [
          { value: 1, label: "Active" },
          { value: 0, label: "In Active" },
        ],

        renderCell: (params) => (
          <CustomChip
            icon={<OnlinePredictionIcon />}
            label={params.value === 1 ? "Active" : "In Active"}
            color={params.value === 1 ? "success" : "error"}
            variant="outlined"
            size="sm"
          />
        ),
      },

      {
        field: "actions",
        headerName: "Actions",
        flex: 0.6,
        minWidth: 150,
        headerAlign: "center",
        align: "center",
        filterable: false,
        sortable: false,
        disableColumnMenu: true,

        renderCell: (params) => (
          <Tooltip title="Edit">
            <IconButton
              size="small"
              onClick={() => handleOpenEdit(params.row)}
              color="primary"
            >
              <EditIcon />
            </IconButton>
          </Tooltip>
        ),
      },
    ],
    [],
  );

  const filteredColumns = useMemo(() => {
    if (permissions.modify || permissions.block || permissions.unblock) {
      return columns;
    }
    return columns.filter((c) => c.field !== "actions");
  }, [columns, permissions]);

  /* ================= RENDER ================= */

  return (
    <Box
      sx={{
        height: 650,
        width: "100%",
        overflow: "hidden",
        display: "flex",
        flexDirection: "column",
      }}
    >
      <Box
        sx={{
          flex: 1,
          width: "100%",
          overflow: "hidden",
        }}
      >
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
            toolbar: CustomDataGridToolbar,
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
      </Box>

      <Box
        sx={{
          height: 64,
          flexShrink: 0,
          display: "flex",
          justifyContent: "flex-end",
          alignItems: "center",
          px: 1,
          pb: 1,
        }}
      >
        <Box
          className="fab-hover-area"
          sx={{
            position: "relative",
            width: 220,
            height: 48,
            flexShrink: 0,
            transform: "translateY(8px)",
          }}
        >
          <FabStyle onClick={handleOpenCreate} color="primary">
            <span className="create-circle-text">Create CGL</span>

            <AddIcon
              sx={{
                margin: 0,
                flexShrink: 0,
              }}
            />
          </FabStyle>
        </Box>
      </Box>

      <CGLDialog
        open={openDialog}
        onClose={() => setOpenDialog(false)}
        onSaved={handleSaved}
        editInitialData={editRow}
        accountClassifications={ACCOUNT_CLASSIFICATIONS}
        permissions={permissions}
      />
    </Box>
  );
}




import React, { useEffect, useMemo, useRef, useState } from "react";
import {
  Box,
  Button,
  Dialog,
  DialogContent,
  Grid,
  IconButton,
  Stack,
  TextField,
  Typography,
  Tooltip,
  MenuItem,
  DialogActions,
  Divider,
  styled,
} from "@mui/material";

import {
  Edit as EditIcon,
  Add as AddIcon,
  Close as CloseIcon,
} from "@mui/icons-material";
import ErrorOutlineIcon from "@mui/icons-material/ErrorOutline";
import useApi from "../../hooks/useApi";
import useCustomSnackbar from "../../utils/useCustomSnackbar";
import {
  CircleTab1Container,
  CircleMasterDataGrid,
  CircleTab1Addicon,
  CircleTab1Fab,
  CircleTab1Grid,
  Circletab1DialogTitle,
} from "./CircleMasterStyle";

const OverlayBox = styled(Box)(() => ({
  display: "flex",
  flexDirection: "column",
  height: "100%",
  justifyContent: "center",
  alignItems: "center",
}));

const CustomNoRowsOverlay = () => {
  return (
    <OverlayBox>
      <ErrorOutlineIcon fontSize="large" />
      <Typography variant="h5" fontSize="1.2rem">
        Data is not available
      </Typography>
    </OverlayBox>
  );
};

export default function CircleMasterTab() {
  const [rows, setRows] = useState([]);
  const [zones, setZones] = useState([]);
  const [open, setOpen] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [loading, setLoading] = useState(true);
  const snackbar = useCustomSnackbar();
  const [originalData, setOriginalData] = useState(null); // New state for original data
  const [isDataSame, setIsDataSame] = useState(true);
  const { callApi } = useApi();

  const [circleData, setCircleData] = useState({
    circleCode: "",
    circleName: "",
    zoneCode: "",
  });
  const [errors, setErrors] = useState({});

  const checkDataEquality = (current, original) => {
    if (!original) return true; // If no original data, assume they are "same" initially for disable state
    return (
      current.circleName === original.circleName &&
      current.zoneCode === original.zoneCode
      // currencyCode is excluded as it is the ID and likely read-only
    );
  };

  // --- debounce/snackbar control ---
  const snackGateRef = useRef(true);
  const notifyOnce = (msg, variant = "warning") => {
    if (!snackGateRef.current) return;
    snackGateRef.current = false;
    snackbar(msg, variant);
    setTimeout(() => (snackGateRef.current = true), 900);
  };

  // --- Fetch Data ---
  const fetchData = async () => {
    try {
      setLoading(true);
      const [zonesRes, circlesRes] = await Promise.all([
        callApi("/CM/common-master/zone-codes", null, "GET"),
        callApi("/CM/common-master/circle-codes", null, "GET"),
      ]);
      setZones(zonesRes?.data ?? []);
      setRows(circlesRes?.data ?? []);
    } catch (err) {
      console.error(err);
      snackbar("Failed to fetch data", "error");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchData();
  }, []);

  useEffect(() => {
    if (editingId && originalData) {
      setIsDataSame(checkDataEquality(circleData, originalData));
    }
  }, [circleData, originalData, editingId]);

  // --- Validation Rules ---
  const reDigits = /^[0-9]*$/;
  // const reDesc = /^[a-zA-Z0-9\s/&(),-]*$/;
  const reDesc = /^(?!.* {2})[a-zA-Z0-9\s/&(),-]*$/;
  const validateField = (name, value) => {
    switch (name) {
      case "circleCode":
        if (!value.trim()) return "Circle Code is required";
        if (!reDigits.test(value)) return "Only digits allowed";
        if (value.length !== 3) return "Must be 3 digits";
        break;

      case "circleName":
        if (!value.trim()) return "Circle Name is required";
        if (!reDesc.test(value))
          return "Invalid Format, Only alphabets, numbers, spaces(single spaces only between words) and ,()&/- are allowed!";
        if (value.trim().length < 5)
          return "Circle Name must be at least 5 characters";
        break;

      case "zoneCode":
        if (!value.trim()) return "Zone Code is required";
        if (!reDesc.test(value)) return "Only letters and digits allowed";
        break;

      default:
        return "";
    }
    return "";
  };

  const isFormValid = useMemo(
    () =>
      !validateField("circleCode", circleData.circleCode) &&
      !validateField("circleName", circleData.circleName) &&
      !validateField("zoneCode", circleData.zoneCode),
    [circleData],
  );

  const handleChange = (e) => {
    const { name } = e.target;
    let { value } = e.target;
    if (name === "circleCode") {
      if (!reDigits.test(value)) {
        notifyOnce("Circle Code accepts digits only");
        return;
      }
      if (value.length > 3) {
        notifyOnce("Circle Code must be 3 digits");
        return;
      }
    }
    if (name === "circleName") {
      if (value && !/^[A-Za-z0-9]$/.test(value[0])) {
        notifyOnce("Should not start with special character");
        return;
      }
      value = value?.toUpperCase();
      if (!reDesc.test(value)) {
        notifyOnce(
          "Invalid Format, Only alphabets, spaces(single spaces only between words) and ,()&/- are allowed!",
        );
        return;
      }
      if (name === "zoneCode" && !reDesc.test(value)) {
        notifyOnce("Zone Code accepts only letters/digits");
        return;
      }
    }
    setCircleData((prev) => ({ ...prev, [name]: value }));
    setErrors((prev) => ({ ...prev, [name]: validateField(name, value) }));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();

    if (editingId && isDataSame) {
      snackbar("No Changes Detected!", "warning");
      return; // Stop submission
    }
    const isEditing = editingId;
    if (!isEditing) {
      const circleExists = rows.some(
        (row) => row.circleCode === circleData.circleCode,
      );
      if (circleExists) {
        snackbar("Circle code already exist", "warning");
        return;
      }
    }

    const allErrors = {
      circleCode: validateField("circleCode", circleData.circleCode),
      circleName: validateField("circleName", circleData.circleName),
      zoneCode: validateField("zoneCode", circleData.zoneCode),
    };
    setErrors(allErrors);

    const valid = Object.values(allErrors).every((v) => !v);
    if (!valid) {
      notifyOnce("Please fix validation errors", "error");
      return;
    }

    const selectedZone = zones.find(
      (z) => String(z.id) === String(circleData.zoneCode),
    );

    const payloadData = {
      requestType: "CIRCLE",
      changeType: editingId ? "UPDATE" : "ADD",
      targetId: circleData.circleCode,
      payload: {
        circleCode: circleData.circleCode,
        circleName: circleData.circleName,
        zoneCode: circleData.zoneCode,
        zoneDescription: selectedZone?.description,
      },
    };

    try {
      const response = await callApi("/CR/create-request", payloadData, "POST");
      if (response) {
        snackbar(
          editingId
            ? "Circle update request submitted successfully with request id " +
                response?.data?.id
            : "Circle creation request submitted successfully with request id " +
                response?.data?.id,
          "success",
        );
        handleClose();
        fetchData();
      }
    } catch (err) {
      snackbar(err?.message || "Request failed", "error");
    }
  };

  const handleEdit = (row) => {
    const initialData = {
      circleCode: String(row.circleCode ?? ""),
      circleName: String(row.circleName ?? ""),
      zoneCode: String(row.zoneCode ?? ""),
    };
    setCircleData(initialData);
    setOriginalData(initialData); // Store the original data here
    setEditingId(row.circleCode);
    setOpen(true);
    setIsDataSame(true);
  };

  const handleClose = () => {
    setOpen(false);
    setCircleData({
      circleCode: "",
      circleName: "",
      zoneCode: "",
    });
    setOriginalData(null); // Clear original data on close
    setErrors({});
    setEditingId(null);
    setIsDataSame(true);
  };

  // --- Columns ---
  const columns = useMemo(
    () => [
      {
        field: "circleCode",
        headerName: "Circle Code",
        flex: 1.2,
        minWidth: 160,
      },
      {
        field: "circleName",
        headerName: "Circle Name",
        flex: 2,
        minWidth: 150,
      },
      {
        field: "zoneCode",
        headerName: "Zone",
        filterable: false,
        disableColumnMenu: true,
        flex: 2,
        minWidth: 200,
        valueGetter: (params) => {
          const zone = zones.find((z) => String(z.id) === String(params));
          return zone ? zone.description : "N/A";
        },
      },
      {
        field: "actions",
        headerName: "Actions",
        flex: 0.8,
        minWidth: 150,
        filterable: false,
        sortable: false,
        disableColumnMenu: true,
        align: "center",
        headerAlign: "center",
        renderCell: (params) => (
          <Tooltip title="Edit">
            <IconButton color="primary" onClick={() => handleEdit(params.row)}>
              <EditIcon />
            </IconButton>
          </Tooltip>
        ),
      },
    ],
    [zones],
  );

  return (
    <CircleTab1Container sx={{
          height:760,
          width:"100%",
          overflow:"hidden",
          display:"flex",
          flexDirection:"column",
        }}>
          <Box sx={{
            flex:1,minHeight:0,width:"100%",overflow:"hidden",
          }}>
      <CircleMasterDataGrid
        loading={loading}
        rows={rows}
        columns={columns}
        disableRowSelectionOnClick
        getRowId={(row) => row.circleCode}
        pageSizeOptions={[5, 10, 25, 50]}
        initialState={{
          pagination: { paginationModel: { pageSize: 10, page: 0 } },
          sorting: { sortModel: [{ field: "circleCode", sort: "asc" }] },
        }}
        sx={{
          height:"100%",
          width: "100%",
         "& .MuiDataGrid-columnHeaders": {
          backgroundColor: "#f5f5f5 !important",
          fontWeight: 700,
          borderBottom: "2px solid rgba(88, 70, 159, 0.2)",
          position: 'sticky',
          top: 0,
          zIndex: 1,
        },
        }}
        localeText={{
          noRowsLabel: "No Circle Records Found",
        }}
        slots={{
          noRowsOverlay: CustomNoRowsOverlay,
        }}
      /></Box>
            
            <Box
                sx={{
                  height:64,
                  flexShrink:0,
                  display:"flex",
                  justifyContent:"flex-end",
                  alignItems:"center",
                  px:1,
                  pb:1,
                }}
            >
              <Box
              className="fab-hover-area"
              sx={{
                position:"relative",
                width:220,
                height:48,
                flexShrink:0,
                transform:"translateY(8px)",
              }}>
              <CircleTab1Fab
                onClick={() => setOpen(true)}
                color="primary"
              >
      
                <span className="create-circle-text">
                  Create Circle
                </span>
                
                <AddIcon />
                
              </CircleTab1Fab>
              </Box>
            </Box>

      {/* Dialog Form */}
      <Dialog open={open} maxWidth="sm" fullWidth="true">
        <Box component="form" onSubmit={handleSubmit}>
          <Circletab1DialogTitle>
            <Stack
              // margin={-1}
              direction="row"
              justifyContent="space-between"
              alignItems="center"
            >
              <Typography variant="h6" color="primary">
                {editingId ? "Edit Circle" : "Add New Circle"}
              </Typography>
              <IconButton onClick={handleClose}>
                <CloseIcon />
              </IconButton>
            </Stack>
          </Circletab1DialogTitle>

          <Divider />

          <DialogContent>
            <CircleTab1Grid container spacing={3}>
              <Grid size={{ xs: 12 }}>
                <TextField
                  fullWidth
                  label="Circle Code *"
                  name="circleCode"
                  value={circleData.circleCode}
                  onChange={handleChange}
                  disabled={!!editingId}
                  error={!!errors.circleCode}
                  helperText={errors.circleCode || "Exactly 3 digits"}
                  inputProps={{ maxLength: 3, inputMode: "numeric" }}
                />
              </Grid>

              <Grid size={{ xs: 12 }}>
                <TextField
                  fullWidth
                  label="Circle Name *"
                  name="circleName"
                  value={circleData.circleName}
                  onChange={handleChange}
                  error={!!errors.circleName}
                  inputProps={{ maxLength: 40 }}
                  helperText={
                    errors.circleName ||
                    "Allowed 5-40 characters (A-Z, 0-9, spaces,/,&,(,),- )"
                  }
                />
              </Grid>

              <Grid size={{ xs: 12 }}>
                <TextField
                  fullWidth
                  select
                  label="Zone *"
                  name="zoneCode"
                  value={circleData.zoneCode}
                  onChange={handleChange}
                  error={!!errors.zoneCode}
                  helperText={errors.zoneCode || "Select corresponding Zone"}
                >
                  {zones.map((zone) => (
                    <MenuItem key={zone.id} value={zone.id}>
                      {zone.description}
                    </MenuItem>
                  ))}
                </TextField>
              </Grid>
            </CircleTab1Grid>
          </DialogContent>
          <Divider></Divider>
          <DialogActions>
            <Button
              type="submit"
              variant="contained"
              startIcon={editingId ? <EditIcon /> : <AddIcon />}
              disabled={!isFormValid}
            >
              {editingId ? "Update" : "Add"}
            </Button>
          </DialogActions>
        </Box>
      </Dialog>
    </CircleTab1Container>
  );
}


import React, { useEffect, useMemo, useRef, useState } from "react";
import {
  Box,
  Button,
  Dialog,
  DialogContent,
  DialogTitle,
  Fab,
  Grid,
  IconButton,
  Stack,
  TextField,
  Typography,
  Tooltip,
  CircularProgress,
  DialogActions,
  Divider,
  styled,
} from "@mui/material";
import { DataGrid } from "@mui/x-data-grid";
import {
  Edit as EditIcon,
  Add as AddIcon,
  Close as CloseIcon,
} from "@mui/icons-material";
import useApi from "../../hooks/useApi";
import useCustomSnackbar from "../../utils/useCustomSnackbar";
import { CurrencyMasterStyles } from "./CurrencyMasterStyles";
import { currencyFormatterWith6Decimals } from "../../utils/NumberFormat";
import ErrorOutlineIcon from "@mui/icons-material/ErrorOutline";

const OverlayBox = styled(Box)(() => ({
  display: "flex",
  flexDirection: "column",
  height: "100%",
  justifyContent: "center",
  alignItems: "center",
}));

const CustomNoRowsOverlay = () => {
  return (
    <OverlayBox>
      <ErrorOutlineIcon fontSize="large" />
      <Typography variant="h5" fontSize="1.2rem">
        No data to display yet
      </Typography>
    </OverlayBox>
  );
};

export default function CurrencyMasterTab() {
  const [rows, setRows] = useState([]);
  const [open, setOpen] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [loading, setLoading] = useState(true);
  const [originalData, setOriginalData] = useState(null);
  const snackbar = useCustomSnackbar();
  const { callApi } = useApi();

  const [currencyData, setCurrencyData] = useState({
    currencyCode: "",
    currencyName: "",
    currencyRate: "",
  });
  const [errors, setErrors] = useState({});

  const reDigits = /^\d{0,6}(\.\d{0,6})?$/;
  const reDesc = /^[A-Za-z\s]*$/;

  const snackGateRef = useRef(true);
  const notifyOnce = (msg, variant = "warning") => {
    if (!snackGateRef.current) return;
    snackGateRef.current = false;
    snackbar(msg, variant);
    setTimeout(() => (snackGateRef.current = true), 900);
  };

  // --- Fetch Data ---
  const fetchData = async () => {
    try {
      setLoading(true);
      const currenciesResponse = await callApi(
        "/CM/common-master/currency-master",
        null,
        "GET",
      );
      setRows(currenciesResponse?.data ?? []);
    } catch (err) {
      snackbar("Failed to fetch currencies", "error");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchData();
  }, []);

  const validateField = (name, value) => {
    switch (name) {
      case "currencyCode":
        if (!value.trim()) return "Please provide the required currency code.";
        if (!reDesc.test(value)) return "Only letters are allowed.";
        if (value.length !== 3)
          return "Must be exactly 3 uppercase letters for currency code.";
        break;

      case "currencyName":
        if (!value.trim())
          return "Please provide the required currency name to proceed.";
        if (!reDesc.test(value))
          return "Invalid characters (letters and spaces only).";
        if (value.trim().length < 4)
          return "Currency Name must be atleast 4 characters.";
        if (value.length > 30)
          return "Currency Name must not exceed more than 20 characters.";
        break;

      case "currencyRate":
        if (!value.trim()) return "Please provide the required currency rate.";
        if (!reDigits.test(value))
          return "Invalid format. Max 6 digits before decimal, up to 6 after (e.g., 123456.123456).";
        if (value.endsWith(".")) {
          return "Invalid currency rate format.";
        }
        if (Number(value) === 0) {
          return "Currency Rate cannot be zero.";
        }
        break;

      default:
        return "";
    }
    return "";
  };

  const isFormValid = () => {
    let tempErrors = {};
    tempErrors.currencyCode = editingId
      ? ""
      : validateField("currencyCode", currencyData.currencyCode);
    tempErrors.currencyName = validateField(
      "currencyName",
      currencyData.currencyName,
    );
    tempErrors.currencyRate = editingId
      ? ""
      : validateField("currencyRate", currencyData.currencyRate);

    return Object.values(tempErrors).every((v) => !v);
  };

  const checkDataEquality = (current, original) => {
    if (!original) return true;
    return current.currencyName === original.currencyName;
  };

  const handleChange = (e) => {
    let { name, value } = e.target;
    let errorMsg = "";

    if (name === "currencyCode") {
      const upperValue = value.toUpperCase();

      if (/[^A-Z]/.test(upperValue)) {
        setErrors((prev) => ({
          ...prev,
          currencyCode: "Special Characters and Numericals are not allowed.",
        }));
        return;
      }
      value = upperValue.slice(0, 3);
      setErrors((prev) => ({
        ...prev,
        currencyCode:
          value.length < 3
            ? "Currency Code Must be 3 uppercase letters (e.g.,USD,INR)."
            : "",
      }));
    }

    if (name === "currencyName") {
      if (value !== "" && !/^[A-Za-z ]*$/.test(value)) {
        setErrors((prev) => ({
          ...prev,
          currencyName: "Special Characters and Numericals are not allowed.",
        }));
        return;
      }
      value = value.slice(0, 30);
    }

    if (name === "currencyRate") {
      if (value !== "" && !/^[0-9.]*$/.test(value)) {
        setErrors((prev) => ({
          ...prev,
          currencyRate: "Special Characters and Alphabeticals are not allowed.",
        }));
        return;
      }
      if (!/^\d{0,6}(\.\d{0,6})?$/.test(value)) {
        return;
      }
    }

    setCurrencyData((prev) => ({ ...prev, [name]: value }));

    errorMsg = validateField(name, value);
    setErrors((prev) => ({ ...prev, [name]: errorMsg }));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();

    const allErrors = {
      currencyCode: editingId
        ? ""
        : validateField("currencyCode", currencyData.currencyCode),
      currencyName: validateField("currencyName", currencyData.currencyName),
      currencyRate: editingId
        ? ""
        : validateField("currencyRate", currencyData.currencyRate),
    };
    setErrors(allErrors);

    const valid = Object.values(allErrors).every((v) => !v);
    if (!valid) {
      notifyOnce("Please fix validation errors.", "error");
      return;
    }

    const isEditing = !!editingId;
    if (isEditing && checkDataEquality(currencyData, originalData)) {
      snackbar("No Changes Detected!", "warning");
      return;
    }

    if (!isEditing) {
      const currencyExists = rows.some(
        (row) =>
          row.currencyCode.toUpperCase() ===
          currencyData.currencyCode.toUpperCase(),
      );
      if (currencyExists) {
        snackbar("Currency code already exists.", "warning");
        return;
      }
    }

    let payloadData;
    if (isEditing) {
      payloadData = {
        requestType: "CURRENCY",
        changeType: "UPDATE",
        payload: {
          currencyCode: currencyData.currencyCode,
          currencyName: currencyData.currencyName,
          flag: 1,
          currencyRate: originalData.currencyRate,
        },
      };
    } else {
      payloadData = {
        requestType: "CURRENCY",
        changeType: "ADD",
        payload: {
          currencyCode: currencyData.currencyCode,
          currencyName: currencyData.currencyName,
          flag: 0,
          currencyRate: parseFloat(currencyData.currencyRate) || 0,
        },
      };
    }

    try {
      const response = await callApi("/CR/create-request", payloadData, "POST");
      if (response) {
        snackbar(
          editingId
            ? "Currency update request submitted successfully with request id " +
                response?.data?.id
            : "Currency creation request submitted successfully with request id " +
                response?.data?.id,
          "success",
        );
        handleClose();
        fetchData();
      }
    } catch (err) {
      snackbar(err?.message || "Request failed.", "error");
    }
  };

  const handleEdit = (row) => {
    const initialData = {
      currencyCode: String(row.currencyCode ?? ""),
      currencyName: String(row.currencyName ?? ""),
      currencyRate: String(row.currencyRate ?? ""),
    };
    setCurrencyData(initialData);
    setOriginalData(initialData);
    setEditingId(row.currencyCode);
    setOpen(true);
    setErrors({});
  };

  const handleClose = () => {
    setOpen(false);
    setCurrencyData({
      currencyCode: "",
      currencyName: "",
      currencyRate: "",
    });
    setOriginalData(null);
    setErrors({});
    setEditingId(null);
  };

  const handleBlur = (e) => {
    const { name } = e.target;

    setErrors((prev) => ({
      ...prev,
      [name]: "",
    }));
  };

  const columns = useMemo(
    () => [
      {
        field: "currencyCode",
        headerName: "Currency Code",
        flex: 1.2,
        minWidth: 200,
        sortable: true,
      },
      {
        field: "currencyName",
        headerName: "Currency Name",
        flex: 1,
        minWidth: 200,
        sortable: true,
      },
      {
        field: "currencyRate",
        headerName: "Currency Rate",
        flex: 1,
        minWidth: 150,
        align: "right",
        headerAlign: "right",
        sortable: true,
        renderCell: (params) =>
          currencyFormatterWith6Decimals("INR").format(params.value),
      },
      {
        field: "actions",
        headerName: "Actions",
        flex: 0.8,
        minWidth: 150,
        align: "center",
        headerAlign: "center",

        filterable: false,
        sortable: false,
        disableColumnMenu: true,
        renderCell: (params) => (
          <Box
            sx={{
              width: "100%",
              height: "100%",
              display: "flex",
              justifyContent: "center",
              alignItems: "center",
            }}
          >
            <Tooltip title="Edit">
              <IconButton
                onClick={() => handleEdit(params.row)}
              >
                <EditIcon  />
              </IconButton>
            </Tooltip>
          </Box>
        ),
      },
    ],
    [],
  );

  return (
    <Box sx={{
      height:760,
      width:"100%",
      overflow:"hidden",
      display:"flex",
      flexDirection:"column",
    }}>
      <Box sx={{
        flex:1,minHeight:0,width:"100%",overflow:"hidden",
      }}>
      <DataGrid
        loading={loading}
        rows={rows}
        columns={columns}
        disableRowSelectionOnClick
        getRowId={(row) => row.currencyCode}
        pageSizeOptions={[5, 10, 25, 50]}
        initialState={{
          pagination: { paginationModel: { pageSize: 10, page: 0 } },
          sorting: { sortModel: [{ field: "currencyCode", sort: "asc" }] },
        }}
         sx={{
          height:"100%",
          width: "100%",
         "& .MuiDataGrid-columnHeaders": {
          backgroundColor: "#f5f5f5 !important",
          fontWeight: 700,
          borderBottom: "2px solid rgba(88, 70, 159, 0.2)",
          position: 'sticky',
          top: 0,
          zIndex: 1,
        },
        }}
        localeText={{
          noRowsLabel: "No Currency Records Found",
        }}
        slots={{
          noRowsOverlay: CustomNoRowsOverlay,
        }}
      /></Box>
      
      <Box
          sx={{
            height:64,
            flexShrink:0,
            display:"flex",
            justifyContent:"flex-end",
            alignItems:"center",
            px:1,
            pb:1,
          }}
      >
        <Box
        className="fab-hover-area"
        sx={{
          position:"relative",
          width:220,
          height:48,
          flexShrink:0,
          transform:"translateY(8px)",
        }}>
        <Fab
        sx={CurrencyMasterStyles.fabButton}
          onClick={() => setOpen(true)}
          color="primary"
        >

          <span className="create-circle-text">
            Create Currency
          </span>
          
          <AddIcon />
          
        </Fab>
        </Box>
      </Box>

      <Dialog open={open} maxWidth="sm" fullWidth>
        <Box component="form" onSubmit={handleSubmit}>
          <DialogTitle>
            <Stack
              direction="row"
              justifyContent="space-between"
              alignItems="center"
              sx={CurrencyMasterStyles.dialogTitleStack}
            >
              <Typography variant="h6" color="primary">
                {editingId ? "Edit Currency" : "Add New Currency"}
              </Typography>
              <IconButton onClick={handleClose}>
                <CloseIcon />
              </IconButton>
            </Stack>
          </DialogTitle>

          <Divider />

          <DialogContent>
            <Grid
              container
              spacing={3}
              sx={CurrencyMasterStyles.dialogContentGrid}
            >
              {/* Currency Code */}
              <Grid size={{ xs: 12 }}>
                <TextField
                  fullWidth
                  required
                  label="Currency Code"
                  name="currencyCode"
                  variant="outlined"
                  value={currencyData.currencyCode}
                  onChange={handleChange}
                  onBlur={handleBlur}
                  disabled={!!editingId}
                  error={!!errors.currencyCode}
                  helperText={
                    editingId
                      ? ""
                      : errors.currencyCode ||
                        "Must be 3 uppercase letters (e.g.,USD,INR)."
                  }
                  inputProps={{
                    maxLength: 3,
                    style: { textTransform: "uppercase" },
                  }}
                />
              </Grid>

              {/* Currency Name */}
              <Grid size={{ xs: 12 }}>
                <TextField
                  fullWidth
                  required
                  label="Currency Name"
                  name="currencyName"
                  variant="outlined"
                  value={currencyData.currencyName}
                  onChange={handleChange}
                  onBlur={handleBlur}
                  error={!!errors.currencyName}
                  helperText={
                    errors.currencyName ||
                    "Min 4 and Max 30 characters (letters and spaces only)."
                  }
                  sx={CurrencyMasterStyles.textField}
                  inputProps={{ maxLength: 30 }}
                />
              </Grid>

              {/* Currency Rate */}
              <Grid size={{ xs: 12 }}>
                <TextField
                  fullWidth
                  required
                  name="currencyRate"
                  label="Currency Rate"
                  variant="outlined"
                  value={currencyData.currencyRate}
                  onPaste={(e) => e.preventDefault()} // This works directly on the TextField
                  onChange={handleChange}
                  onBlur={handleBlur}
                  error={!!errors.currencyRate}
                  disabled={!!editingId}
                  helperText={
                    editingId
                      ? ""
                      : errors.currencyRate ||
                        "Max 6 digits before decimal, up to 6 after (e.g., 123456.123456) and paste is not allowed."
                  }
                  inputProps={{ maxLength: 13, inputMode: "decimal" }}
                />
              </Grid>
            </Grid>
          </DialogContent>

          <Divider />

          <DialogActions sx={CurrencyMasterStyles.dialogActions}>
            <Button
              type="submit"
              variant="contained"
              startIcon={editingId ? <EditIcon /> : <AddIcon />}
              disabled={
                !isFormValid() ||
                (editingId && checkDataEquality(currencyData, originalData))
              }
            >
              {editingId ? "Update" : "Add"}
            </Button>
          </DialogActions>
        </Box>
      </Dialog>
    </Box>
  );
}
