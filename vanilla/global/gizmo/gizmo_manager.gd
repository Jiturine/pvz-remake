class_name GizmoManager extends Node
## Gizmo 管理器
##
## 集中管理所有 3D 几何体在 2D 世界的线框可视化
## 组件在 enter_context() / exit_context() 中调用 add_box、add_sphere 与 remove。

enum Shape {
	Box = 0,
	Sphere = 1,
}

const GIZMO_SEGMENTS := 24

## 是否显示已经注册的调试线框；隐藏时仍继续接收新实体的注册。
var visible: bool = false:
	set(value):
		visible = value
		if _canvas and is_instance_valid(_canvas):
			_canvas.visible = value

## 可见类别；空数组显示全部，数组中的空 StringName 可筛选未分类条目。
var visible_categories: Array[StringName] = []

var _entries: Array[GizmoEntry] = []
var _next_id: int = 0
var _canvas: GizmoCanvas = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if not InputMap.has_action(&"vanilla:toggle_gizmos") or not event.is_action_pressed(&"vanilla:toggle_gizmos"):
		return
	if not get_tree().current_scene is Board:
		return
	visible = not visible
	get_viewport().set_input_as_handled()

class GizmoEntry extends RefCounted:
	var id: int
	var source: Node
	var category: StringName
	var shape: int          # Shape enum
	var get_center: Callable  # () -> Vector3   3D 世界坐标中心
	var get_params: Callable  # () -> Variant   Box→Vector3 half_extents / Sphere→float radius
	var get_color: Callable   # () -> Color

	func _init(p_id: int, p_source: Node, p_category: StringName, p_shape: int,
			p_get_center: Callable, p_get_params: Callable, p_get_color: Callable) -> void:
		id = p_id
		source = p_source
		category = p_category
		shape = p_shape
		get_center = p_get_center
		get_params = p_get_params
		get_color = p_get_color

## 注册 Box 线框
## [param source] 为来源节点（用于自动清理追踪）
## [param get_center] 返回 box 中心 3D 世界坐标 () -> Vector3
## [param get_half_extents] 返回 box 半边长 () -> Vector3
## [param color]       Color 或 () -> Color
## [param category]    自定义类别名称，可为空
## 返回 gizmo ID
func add_box(source: Node, get_center: Callable, get_half_extents: Callable,
		color: Variant = Color.GREEN, category: StringName = &"") -> int:
	return _add_entry(source, category, Shape.Box, get_center, get_half_extents, _to_color_callable(color))

## 注册 Sphere 线框
## [param source]      来源节点（用于自动清理追踪）
## [param get_center]  返回球心 3D 世界坐标 () -> Vector3
## [param get_radius]  返回半径 () -> float
## [param color]       Color 或 () -> Color
## [param category]    自定义类别名称，可为空
## 返回 gizmo ID
func add_sphere(source: Node, get_center: Callable, get_radius: Callable,
		color: Variant = Color.YELLOW, category: StringName = &"") -> int:
	return _add_entry(source, category, Shape.Sphere, get_center, get_radius, _to_color_callable(color))

## 注销 gizmo
func remove(id: int) -> void:
	for i in range(_entries.size()):
		if _entries[i].id == id:
			_entries.remove_at(i)
			return

## 清除所有注册的 gizmo
func clear() -> void:
	_entries.clear()

## 修改 gizmo 参数回调
## Box: get_params 返回 Vector3 half_extents
## Sphere: get_params 返回 float radius
func set_params(id: int, get_params: Callable) -> void:
	var entry := _find_entry(id)
	if entry:
		entry.get_params = get_params

## 修改 gizmo 中心位置回调
func set_center(id: int, get_center: Callable) -> void:
	var entry := _find_entry(id)
	if entry:
		entry.get_center = get_center

## 修改 gizmo 颜色（Color 或 Callable）
func set_color(id: int, color: Variant) -> void:
	var entry := _find_entry(id)
	if entry:
		entry.get_color = _to_color_callable(color)

## 批量修改 gizmo 属性（传 null 的字段保持不变）
func update(id: int, get_center: Callable = Callable(), get_params: Callable = Callable(), color: Variant = Callable()) -> void:
	var entry := _find_entry(id)
	if not entry:
		return
	if get_center.is_valid():
		entry.get_center = get_center
	if get_params.is_valid():
		entry.get_params = get_params
	if color.is_valid():
		entry.get_color = _to_color_callable(color)

## 为当前场景创建线框画布。
func ensure_canvas() -> void:
	var scene_root := get_tree().current_scene
	if not scene_root:
		return

	if _canvas and is_instance_valid(_canvas) and _canvas.get_parent() == scene_root:
		_canvas.visible = visible
		return

	if _canvas and is_instance_valid(_canvas):
		_canvas.queue_free()
	_canvas = null

	_canvas = GizmoCanvas.new(self)
	_canvas.name = "GizmoCanvas"
	_canvas.z_as_relative = false
	_canvas.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_canvas.visible = visible
	scene_root.add_child(_canvas)
	_canvas.tree_exiting.connect(_on_canvas_tree_exiting)


func _on_canvas_tree_exiting() -> void:
	_canvas = null


func _add_entry(source: Node, category: StringName, shape: int,
		get_center: Callable, get_params: Callable, get_color: Callable) -> int:
	var id := _next_id
	_next_id += 1
	_entries.append(GizmoEntry.new(id, source, category, shape, get_center, get_params, get_color))
	return id


func _find_entry(id: int) -> GizmoEntry:
	for entry in _entries:
		if entry.id == id:
			return entry
	return null

func _to_color_callable(value: Variant) -> Callable:
	if value is Callable:
		return value as Callable
	var c := Color(value)
	return func(): return c

## GizmoCanvas — 单例 Node2D，挂在 Board 上统一绘制所有线框
class GizmoCanvas extends Node2D:
	var _manager: GizmoManager

	func _init(manager: GizmoManager) -> void:
		_manager = manager

	func _process(_delta: float) -> void:
		# 每帧清理来源已释放的过期条目
		var stale_ids: Array[int] = []
		for entry in _manager._entries:
			if not is_instance_valid(entry.source):
				stale_ids.append(entry.id)
		for id in stale_ids:
			_manager.remove(id)

		queue_redraw()

	func _draw() -> void:
		var field := _find_field()
		if not field:
			return

		for entry in _manager._entries:
			if not is_instance_valid(entry.source):
				continue
			if not _manager.visible_categories.is_empty() and entry.category not in _manager.visible_categories:
				continue

			var center: Vector3 = entry.get_center.call()
			var color: Color = entry.get_color.call()

			if entry.shape == Shape.Box:
				_draw_box(field, center, entry.get_params.call() as Vector3, color)
			elif entry.shape == Shape.Sphere:
				_draw_sphere(field, center, entry.get_params.call() as float, color)

	func _find_field() -> Position3DField:
		var parent := get_parent()
		if parent is Position3DField:
			return parent as Position3DField
		return null

	func _draw_box(field: Position3DField, center: Vector3, half_extents: Vector3, color: Color) -> void:
		var corners: Array[Vector3] = []
		for sz in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sx in [-1.0, 1.0]:
					corners.append(center + Vector3(
						sx * half_extents.x,
						sy * half_extents.y,
						sz * half_extents.z,
					))

		var pts: Array[Vector2] = []
		for c in corners:
			pts.append(field.coord_3d_to_2d(c))

		var edges := [
			[0, 1], [0, 2], [0, 4], [1, 3], [1, 5],
			[2, 3], [2, 6], [3, 7], [4, 5], [4, 6],
			[5, 7], [6, 7],
		]

		for e in edges:
			draw_line(pts[e[0]], pts[e[1]], color, 1.0)

	func _draw_sphere(field: Position3DField, center: Vector3, radius: float, color: Color) -> void:
		var circles: Array[Dictionary] = [
			{ a = Vector3(1.0, 0.0, 0.0), b = Vector3(0.0, 1.0, 0.0) },  # XY (赤道)
			{ a = Vector3(1.0, 0.0, 0.0), b = Vector3(0.0, 0.0, 1.0) },  # XZ
			{ a = Vector3(0.0, 1.0, 0.0), b = Vector3(0.0, 0.0, 1.0) },  # YZ
		]

		for circle in circles:
			var axis_a: Vector3 = circle.a
			var axis_b: Vector3 = circle.b
			var pts: Array[Vector2] = []
			for i in range(GIZMO_SEGMENTS + 1):
				var a := TAU * i / GIZMO_SEGMENTS
				var p := center + axis_a * (radius * cos(a)) + axis_b * (radius * sin(a))
				pts.append(field.coord_3d_to_2d(p))
			for i in range(GIZMO_SEGMENTS):
				draw_line(pts[i], pts[i + 1], color, 1.0)
