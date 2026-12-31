import { useState } from "react";
import {
  Badge,
  Button,
  Menu,
  MenuItem,
  Typography,
  Tooltip,
} from "@mui/material";
import { gridFilterModelSelector, useGridApiContext } from "@mui/x-data-grid";
import FilterAltOutlinedIcon from "@mui/icons-material/FilterAltOutlined";
import DeleteOutlineOutlinedIcon from "@mui/icons-material/DeleteOutlineOutlined";
import toolbarStyles from "./DataGridToolbarStyles";

const DataGridFilterMenu = () => {
  const apiRef = useGridApiContext();
  const [anchorEl, setAnchorEl] = useState(null);

  const filterModel = gridFilterModelSelector(apiRef);

  const activeFilterCount =
    (filterModel.items || []).filter((item) => item.field && item.operator)
      .length + (filterModel.quickFilterValues || []).length;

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
        <MenuItem onClick={handleShowFilters} sx={toolbarStyles.menuItem}>
          <FilterAltOutlinedIcon fontSize="small" />
          <Typography variant="body2">Open filter panel</Typography>
        </MenuItem>

        <MenuItem
          onClick={handleClearFilters}
          disabled={!activeFilterCount}
          sx={toolbarStyles.menuItem}
        >
          <DeleteOutlineOutlinedIcon fontSize="small" />
          <Typography variant="body2">Clear all filters</Typography>
        </MenuItem>
      </Menu>
    </>
  );
};

export default DataGridFilterMenu;
