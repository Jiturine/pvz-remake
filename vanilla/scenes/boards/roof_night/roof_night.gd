class_name RoofNight extends Board

const GRID_COLS := 9
const GRID_ROWS := 5

const GRID_X_MIN := 300.0
const GRID_X_MAX := 1020.0
const GRID_Y_MIN := 170.0
const GRID_Y_MAX := 595.0

const CELL_WIDTH := (GRID_X_MAX - GRID_X_MIN) / GRID_COLS
const CELL_HEIGHT := (GRID_Y_MAX - GRID_Y_MIN) / GRID_ROWS
const Z_SCALE := 80.0
const GRID_ANCHOR_OFFSET_Y := 17.0

const SLOPE_START_X := 0.5
const SLOPE_END_X := 5.5
const SLOPE_HEIGHT_PER_COLUMN := 0.25
const PLATEAU_Z := 1.25


func _ready() -> void:
	super._ready()
	Global.gizmo_manager.ensure_canvas()
	enter_existing_entities()


func get_grid_columns() -> int:
	return GRID_COLS


func get_grid_rows() -> int:
	return GRID_ROWS


func get_ground_z(pos: Vector3) -> float:
	return clampf(pos.x - SLOPE_START_X, 0.0, SLOPE_END_X - SLOPE_START_X) \
		* SLOPE_HEIGHT_PER_COLUMN


## 原版屋顶只在水平区域铺冰
func get_ice_road_left_boundary() -> float:
	return SLOPE_END_X


func is_under_ground(pos: Vector3) -> bool:
	return pos.z < get_ground_z(pos)


func is_in_water(_pos: Vector3) -> bool:
	return false


func get_grid_right_boundary() -> float:
	return GRID_COLS + 0.5


func is_water_row(_row: int) -> bool:
	return false


## 屋顶以第 5 列为界选择对应的弹坑贴图
func get_crater_surface(coord: Vector2i) -> Crater.Surface:
	return Crater.Surface.ROOF_LEFT if coord.x < 5 else Crater.Surface.ROOF_CENTER


func requires_bottom_support(_coord: Vector2i) -> bool:
	return true


## 屏幕点是否落在倾斜后的屋顶网格中
func coord_2d_is_in_grid(pos: Vector2) -> bool:
	if pos.x < GRID_X_MIN or pos.x >= GRID_X_MAX:
		return false
	var base_y := pos.y + _screen_roof_offset_at(pos.x)
	return base_y >= GRID_Y_MIN and base_y < GRID_Y_MAX


## 先消除屋顶坡度造成的屏幕位移，再按 z = 0 的规则寻找格子。
func coord_2d_to_grid(pos: Vector2) -> Vector2i:
	var col := clampi(int((pos.x - GRID_X_MIN) / CELL_WIDTH), 0, GRID_COLS - 1)
	var base_y := pos.y + _screen_roof_offset_at(pos.x)
	var row := clampi(int((base_y - GRID_Y_MIN) / CELL_HEIGHT), 0, GRID_ROWS - 1)
	return Vector2i(col, row)


func coord_grid_to_2d(col: int, row: int) -> Vector2:
	return coord_3d_to_2d(coord_grid_to_3d(col, row))


func coord_2d_y_to_3d_z(y: float) -> float:
	return -y / Z_SCALE


func coord_2d_x_to_3d_x(x: float) -> float:
	return x / CELL_WIDTH


func coord_3d_to_2d(coord: Vector3) -> Vector2:
	return Vector2(
		GRID_X_MIN + coord.x * CELL_WIDTH,
		GRID_Y_MIN + coord.y * CELL_HEIGHT - coord.z * Z_SCALE,
	)


func coord_grid_to_3d(col: int, row: int) -> Vector3:
	var pos := Vector3(
		col + 0.5,
		row + 1.0 - GRID_ANCHOR_OFFSET_Y / CELL_HEIGHT,
		0.0,
	)
	pos.z = get_ground_z(pos)
	return pos


func is_out_of_field(coord: Vector3) -> bool:
	return coord.x > 10.0 or coord.x < -1.0 \
		or coord.z > 10.0 or coord.z < -10.0 \
		or coord.y > 6.0 or coord.y < -1.0


# 当前屏幕横坐标处，屋顶表面相对 z = 0 向上投影了多少像素。
func _screen_roof_offset_at(screen_x: float) -> float:
	var logical_x := (screen_x - GRID_X_MIN) / CELL_WIDTH
	return get_ground_z(Vector3(logical_x, 0.0, 0.0)) * Z_SCALE
