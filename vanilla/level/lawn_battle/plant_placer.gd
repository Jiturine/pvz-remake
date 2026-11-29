class_name PlantPlacer extends RefCounted
## 一次从点击卡片到确认/取消的短生命周期输入会话

## 确认种植到指定行、列时发出
signal confirmed(col: int, row: int)

## 取消种植时发出
signal cancelled

## 左键确认时，格位存在但种植条件未满足。
signal rejected(plan: PlantingPlan)

var puppet: Entity
var ghost: Entity
var board: Board
var _query: Callable

func start(p_puppet: Entity, p_ghost: Entity, p_board: Board, query: Callable):
	puppet = p_puppet
	ghost = p_ghost
	board = p_board
	_query = query
	(ghost as Plant).body.self_modulate.a = 0.5
	puppet.global_position = puppet.get_global_mouse_position()
	Global.add_process_handler(_process_tick)
	Global.add_input_handler(_on_input)

## 落点判断, 屏幕点在场外或种植条件不满足时返回空
func get_placement(mouse_pos: Vector2) -> PlantingPlan:
	var plan := _query_placement(mouse_pos)
	return plan if plan != null and plan.failure.is_empty() else null

func _query_placement(mouse_pos: Vector2) -> PlantingPlan:
	if not board.coord_2d_is_in_grid(mouse_pos):
		return null
	var coord := board.coord_2d_to_grid(mouse_pos)
	return _query.call(coord) as PlantingPlan

func _process_tick(_delta: float) -> void:
	puppet.global_position = puppet.get_global_mouse_position()
	
	# ghost 吸附最近的空闲格子，鼠标超出场地则隐藏
	var plan := get_placement(board.get_global_mouse_position())
	if plan == null:
		ghost.hide()
	else:
		ghost.show()
		ghost.global_position = board.coord_3d_to_2d(plan.position_3d)
		var render_z := Position3DComponent.calculate_render_z_index(plan.position_3d)
		ghost.z_index = render_z

# 左键点击确认，右键点击取消
func _on_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var plan := _query_placement(board.get_global_mouse_position())
		if plan != null:
			if plan.failure.is_empty():
				confirmed.emit(plan.coord.x, plan.coord.y)
			else:
				rejected.emit(plan)
			board.get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		cancelled.emit()
		var vp := (Global.get_scene_root() as Node2D).get_viewport()
		if vp:
			vp.set_input_as_handled()

func stop() -> void:
	Global.remove_process_handler(_process_tick)
	Global.remove_input_handler(_on_input)
