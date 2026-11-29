class_name IceRoad extends Entity
## 冰车僵尸的冰道

## 冰道无刷新后保留时间
const LIFETIME := 30.0

const FADE_TIME := 0.1

# 冰道主体与左端冰帽的贴图重叠宽度
const CAP_OVERLAP_PIXELS := 13.0

## 向右重复铺满的冰面贴图
@export var body_rect: TextureRect

## 裁剪冰面左端
@export var body_host: Control

## 左端冰帽贴图。
@export var cap_sprite: Sprite2D

## 所在行
var row := 0

## 冰道左端的三维水平坐标
var min_x := INF

## 距离完全消失的剩余秒数。
var time_left := LIFETIME

## 是否正在消融
var melting := false

var visual_y := NAN

func save() -> Dictionary:
	var data := super.save()
	data["row"] = row
	data["min_x"] = min_x
	data["time_left"] = time_left
	data["melting"] = melting
	data["visual_y"] = visual_y
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	row = data.get("row", 0)
	min_x = data.get("min_x", INF)
	time_left = data.get("time_left", LIFETIME)
	melting = data.get("melting", false)
	visual_y = data.get("visual_y", NAN)
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_visual()
	)

## 入树前配置所在行和地形允许的覆盖范围。
func setup(p_board: Board, p_row: int, p_min_x: float, p_visual_y: float = NAN) -> void:
	row = p_row
	visual_y = p_visual_y
	min_x = maxf(p_min_x, p_board.get_ice_road_left_boundary())
	time_left = LIFETIME


## 冰车经过时向左延长并重置寿命；已进入消融的冰道不再刷新。
func refresh(p_min_x: float, p_visual_y: float = NAN) -> void:
	var board := context as Board
	## 消融期间冰车不能重新延长或续时
	if melting:
		return
	if p_min_x <= min_x and not is_nan(p_visual_y):
		visual_y = p_visual_y
	min_x = minf(min_x, maxf(p_min_x, board.get_ice_road_left_boundary()))
	time_left = LIFETIME
	_update_visual()


## 查询指定列是否受冰道种植限制，保留原版冰帽12px判定偏移。
func covers_col(col: int) -> bool:
	var board := context as Board
	return time_left > 0.0 and col >= floori(min_x + 12.0 / 80.0) and col < board.get_grid_columns()


## 返回连续场地横坐标是否仍位于冰道上。
func covers_x(x: float) -> bool:
	var board := context as Board
	return time_left > 0.0 and x >= min_x and x <= board.get_grid_right_boundary()


## 将冰道剩余时间压缩到原版火爆辣椒使用的 20 tick，使其快速淡出消融。
func melt(duration: float = 0.2) -> void:
	melting = true
	time_left = minf(time_left, maxf(duration, 0.0))


func enter_context(value: Node) -> void:
	super.enter_context(value)
	_update_visual()


func _process(delta: float) -> void:
	var board := context as Board
	if not board:
		return
	time_left = maxf(time_left - delta, 0.0)
	modulate.a = clampf(time_left / FADE_TIME, 0.0, 1.0)
	if time_left <= 0.0:
		queue_free()


func _update_visual() -> void:
	var board := context as Board
	if not board or is_inf(min_x):
		return
	var start_3d := Vector3(min_x, float(row), 0.0)
	start_3d.z = board.get_ground_z(start_3d)
	var start := board.coord_3d_to_2d(start_3d) + Vector2(0.0, 20.0)
	if not is_nan(visual_y):
		start.y = visual_y
	var end := board.coord_3d_to_2d(Vector3(board.get_grid_right_boundary(), float(row), start_3d.z)).x
	global_position = start
	body_host.position.x = CAP_OVERLAP_PIXELS
	body_host.size.x = maxf(end - start.x - CAP_OVERLAP_PIXELS, 0.0)
	var texture_offset := fposmod(start.x + CAP_OVERLAP_PIXELS, body_rect.texture.get_width())
	body_rect.position.x = -texture_offset
	body_rect.size.x = body_host.size.x + texture_offset
