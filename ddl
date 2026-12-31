
import { Badge, Button, Tooltip } from "@mui/material";
import { gridFilterModelSelector, useGridApiContext } from "@mui/x-data-grid";
import FilterAltOutlinedIcon from "@mui/icons-material/FilterAltOutlined";
import toolbarStyles from "./DataGridToolbarStyles";

const DataGridFilterMenu = () => {
  const apiRef = useGridApiContext();

  const filterModel = gridFilterModelSelector(apiRef);

  const activeFilterCount =
    (filterModel.items || []).filter(
      (item) => item.field && item.operator
    ).length + (filterModel.quickFilterValues || []).length;

  const handleOpenFilters = () => {
    apiRef.current.showFilterPanel();
  };

  return (
    <Tooltip title="Filter data">
      <Button
        onClick={handleOpenFilters}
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
  );
};

export default DataGridFilterMenu;
