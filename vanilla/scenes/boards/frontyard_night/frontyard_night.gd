class_name FrontyardNight extends Board

func _init() -> void:
	crater_surface = Crater.Surface.LAWN_NIGHT

const GRID_COLS := 9
const GRID_ROWS := 5
const GRID_X_MIN := 300.0
const GRID_X_MAX := 1020.0
const GRID_Y_MIN := 80.0
const GRID_Y_MAX := 580.0

const CELL_WIDTH := (GRID_X_MAX - GRID_X_MIN) / GRID_COLS
const CELL_HEIGHT := (GRID_Y_MAX - GRID_Y_MIN) / GRID_ROWS
const Z_SCALE := 80.0
const GRID_ANCHOR_OFFSET_Y := 17.0

func _ready() -> void:
	super._ready()  # 创建 PhysicsServer3D space
	_init_gizmos()

func _init_gizmos() -> void:
	Global.gizmo_manager.ensure_canvas()
	enter_existing_entities()

func get_grid_columns() -> int:
	return GRID_COLS


func get_grid_rows() -> int:
	return GRID_ROWS


func is_under_ground(pos: Vector3) -> bool:
	return pos.z < 0.0


func is_in_water(_pos: Vector3) -> bool:
	return false


func get_grid_right_boundary() -> float:
	return GRID_COLS + 0.5


func is_water_row(_row: int) -> bool:
	return false


func coord_2d_is_in_grid(pos: Vector2) -> bool:
	return pos.x >= GRID_X_MIN and pos.x < GRID_X_MAX \
		and pos.y >= GRID_Y_MIN and pos.y < GRID_Y_MAX

## 格子坐标 → 格子中心的 2D 坐标
func coord_grid_to_2d(col: int, row: int) -> Vector2:
	return Vector2(
		GRID_X_MIN + (col + 0.5) * CELL_WIDTH,
		GRID_Y_MIN + (row + 0.5) * CELL_HEIGHT,
	)

func coord_2d_to_grid(pos: Vector2) -> Vector2i:
	var col := clampi(int((pos.x - GRID_X_MIN) / CELL_WIDTH), 0, GRID_COLS - 1)
	var row := clampi(int((pos.y - GRID_Y_MIN) / CELL_HEIGHT), 0, GRID_ROWS - 1)
	return Vector2i(col, row)

func coord_2d_y_to_3d_z(y: float) -> float:
	return -y / Z_SCALE

func coord_2d_x_to_3d_x(x: float) -> float:
	return x / CELL_WIDTH

## 3D 坐标 → 2D 屏幕坐标
func coord_3d_to_2d(coord: Vector3) -> Vector2:
	return Vector2(
		GRID_X_MIN + coord.x * CELL_WIDTH,
		GRID_Y_MIN + coord.y * CELL_HEIGHT - coord.z * Z_SCALE,
	)

## 格子坐标 → 3D 坐标（植物种植锚点）
func coord_grid_to_3d(col: int, row: int) -> Vector3:
	return Vector3(
		col + 0.5,
		row + 1.0 - GRID_ANCHOR_OFFSET_Y / CELL_HEIGHT,
		0.0,
	)
	
func is_out_of_field(coord: Vector3) -> bool:
	return coord.x > 10 or coord.x < -1 or coord.z > 10 or coord.z < -10 or coord.y > 6 or coord.y < -1
