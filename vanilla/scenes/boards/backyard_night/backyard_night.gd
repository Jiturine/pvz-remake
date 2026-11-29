class_name BackyardNight extends Board
## 泳池后院夜间

const GRID_COLS := 9
const GRID_ROWS := 6
const GRID_X_MIN := 300.0
const GRID_X_MAX := 1020.0
const GRID_Y_MIN := 90.0
const GRID_Y_MAX := 600.0

const CELL_WIDTH := (GRID_X_MAX - GRID_X_MIN) / GRID_COLS
const CELL_HEIGHT := (GRID_Y_MAX - GRID_Y_MIN) / GRID_ROWS
const Z_SCALE := 80.0
const GRID_ANCHOR_OFFSET_Y := 17.0

const POOL_ROWS := [2, 3]

const POOL_ENTRY_X := 9.0

func _init() -> void:
	crater_surface = Crater.Surface.LAWN_NIGHT


func _ready() -> void:
	super._ready()
	Global.gizmo_manager.ensure_canvas()
	enter_existing_entities()


func get_grid_columns() -> int:
	return GRID_COLS


func get_grid_rows() -> int:
	return GRID_ROWS


func is_under_ground(pos: Vector3) -> bool:
	return pos.z < 0.0


func is_in_water(pos: Vector3) -> bool:
	return pos.x >= 0.0 and pos.x < POOL_ENTRY_X and floori(pos.y) in POOL_ROWS


func get_grid_right_boundary() -> float:
	return GRID_COLS + 0.5


func coord_2d_is_in_grid(pos: Vector2) -> bool:
	return pos.x >= GRID_X_MIN and pos.x < GRID_X_MAX \
		and pos.y >= GRID_Y_MIN and pos.y < GRID_Y_MAX

func coord_2d_to_grid(pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int((pos.x - GRID_X_MIN) / CELL_WIDTH), 0, GRID_COLS - 1),
		clampi(int((pos.y - GRID_Y_MIN) / CELL_HEIGHT), 0, GRID_ROWS - 1),
	)


func coord_grid_to_2d(col: int, row: int) -> Vector2:
	return Vector2(
		GRID_X_MIN + (col + 0.5) * CELL_WIDTH,
		GRID_Y_MIN + (row + 0.5) * CELL_HEIGHT,
	)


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
	return Vector3(
		col + 0.5,
		row + 1.0 - GRID_ANCHOR_OFFSET_Y / CELL_HEIGHT,
		0.0,
	)


func is_out_of_field(coord: Vector3) -> bool:
	return coord.x > 10 or coord.x < -1 \
		or coord.z > 10 or coord.z < -10 \
		or coord.y > 7 or coord.y < -1


func is_pool_cell(col: int, row: int) -> bool:
	return col >= 0 and col < GRID_COLS and row in POOL_ROWS


func is_water_row(row: int) -> bool:
	return row in POOL_ROWS
