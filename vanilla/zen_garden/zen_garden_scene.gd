@abstract class_name ZenGardenScene extends Node2D
## 禅境花园的场景基类

## 当前花园的槽位容器。
@export var slots: Node2D

## 存档中的花园容器标识。
@export var scene_id: StringName

## 当前花园可用的稳定槽位标识。
@export var slot_ids: Array[StringName] = []

## 是否只允许放入水生植物。
@export var aquatic_only := false

## 可实例化的单个花园槽位
@export var garden_slot_scene: PackedScene

# 对话输入只交给当前戴夫演出
signal _dialogue_advanced

## 当前参与对话演出的戴夫。
var _dave: CrazyDave

## 当前环境是否使夜行植物休眠
var environment_sleeping := false

## 戴夫开始展示某句对话时触发
signal dialogue_line_shown(index: int)

## 鼠标点击某植物后触发
signal plant_selected(plant: Plant, point: Vector2)

## 是否等待玩家推进当前对话
var _waiting_dialogue_input := false

## 场景退出时取消尚未结束的戴夫演出
var _dialogue_cancelled := false

func _ready() -> void:
	for slot: GardenSlot in slots.get_children():
		slot.clicked.connect(_on_slot_clicked.bind(slot))
	Global.game.zen_garden.attach_scene(self)

## 根据记录展示植物及附属花盆，不创建战场 Geometry。
func show_plant(record: ZenGardenData.PlantRecord, plant: Plant = null) -> void:
	if plant == null:
		plant = Global.entity_registry.create(record.plant_id, &"garden") as Plant
	var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
	garden_comp.bind_record(record)
	var slot_node := get_slot_node(record.slot_id)
	slot_node.show_plant(plant)
	_start_plant_visual(plant)
	refresh_plant_visual(garden_comp)

func _start_plant_visual(plant: Plant, preview := false) -> void:
	plant.set_environment_sleeping(environment_sleeping)
	configure_plant_visual(plant, preview)
	if plant.shadow:
		plant.shadow.hide()


## 成长尺寸由植物本体应用，气泡和花盆保持原尺寸。
func refresh_plant_visual(garden_comp: GardenComponent) -> void:
	(garden_comp.get_parent().get_parent() as GardenSlot).refresh_plant_visual()


## 场景特有动画只在相应视图中装配，不改变植物的战斗状态合同。
func configure_plant_visual(_plant: Plant, _preview := false) -> void:
	pass


## 落点预览只展示盆栽，不启用养护和产币。
func create_placement_preview(record: ZenGardenData.PlantRecord) -> GardenSlot:
	var preview := garden_slot_scene.instantiate() as GardenSlot
	preview.hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate.a = 100.0 / 255.0
	add_child(preview)
	var plant := Global.entity_registry.create(record.plant_id, &"garden") as Plant
	var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
	garden_comp.bind_record(record)
	garden_comp.disable()
	preview.show_plant(plant)
	_start_plant_visual(plant, true)
	preview.refresh_plant_visual()
	return preview


## 控制器提供可落点，各槽位负责显示提示。
func show_placement_slots(indices: Array[StringName]) -> void:
	for slot: GardenSlot in slots.get_children():
		slot.show_placement_hint(slot.slot_id in indices)


## 搬运成功后移除本次场景的展示对象，长期记录由控制器提交。
func remove_plant(garden_comp: GardenComponent) -> void:
	(garden_comp.get_parent().get_parent() as GardenSlot).clear()


## 从布局中选择鼠标所在槽位；是否空置及能否放入由花园机制决定。
func get_slot_node(id: StringName) -> GardenSlot:
	for node in slots.get_children():
		if node is GardenSlot and node.slot_id == id:
			return node
	return null


func get_slot_at(point: Vector2) -> StringName:
	var nearest: StringName = &""
	var distance := INF
	for slot: GardenSlot in slots.get_children():
		var local_point := slot.to_local(point)
		if not slot.contains_point(point):
			continue
		var candidate := local_point.distance_squared_to(slot.hit_area.get_rect().get_center())
		if candidate < distance:
			nearest = slot.slot_id
			distance = candidate
	return nearest


func _input(event: InputEvent) -> void:
	if is_instance_valid(_dave) or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_RIGHT:
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and not slots.is_ancestor_of(hovered):
		return
	if Global.game.zen_garden.get_selected_tool() != &"":
		Global.audio_manager.play_sfx(&"tap2")
		Global.game.zen_garden.clear_selected_tool()
	elif aquatic_only:
		Global.audio_manager.play_sfx(&"tapglass")
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dave):
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]):
			if _waiting_dialogue_input:
				_dialogue_advanced.emit()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
		var plant := get_plant_at(point)
		plant_selected.emit(plant, point)
		if plant != null:
			get_viewport().set_input_as_handled()

func get_plants() -> Array[Plant]:
	var result: Array[Plant] = []
	for slot: GardenSlot in slots.get_children():
		if slot.plant != null:
			result.append(slot.plant)
	return result

func get_plant_at(point: Vector2) -> Plant:
	var nearest: Plant
	var nearest_distance := INF
	for plant in get_plants():
		var marker := plant.get_parent() as GardenSlot
		var local_point := marker.to_local(point)
		if not marker.contains_point(point):
			continue
		var distance := local_point.distance_squared_to(marker.hit_area.get_rect().get_center())
		if distance < nearest_distance:
			nearest = plant
			nearest_distance = distance
	return nearest


func _on_slot_clicked(slot: GardenSlot) -> void:
	if is_instance_valid(_dave):
		if _waiting_dialogue_input:
			_dialogue_advanced.emit()
		return
	plant_selected.emit(slot.plant, get_global_mouse_position())


func _exit_tree() -> void:
	_dialogue_cancelled = true
	_waiting_dialogue_input = false
	_dialogue_advanced.emit()


## 展示花园戴夫对话；输入与动画属于场景，不负责提交教学进度。
func show_dave_dialogue(lines: Array[String]) -> bool:
	_dialogue_cancelled = false
	_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	add_child(_dave)
	_dave.entered.connect(_dialogue_advanced.emit, CONNECT_ONE_SHOT)
	_dave.enter()
	await _dialogue_advanced
	if _dialogue_cancelled:
		return false
	_waiting_dialogue_input = true
	for index in lines.size():
		dialogue_line_shown.emit(index)
		if _dialogue_cancelled:
			return false
		_dave.talk(lines[index])
		await _dialogue_advanced
		if _dialogue_cancelled:
			return false
	_waiting_dialogue_input = false
	_dave.clear_message()
	_dave.left.connect(_dialogue_advanced.emit, CONNECT_ONE_SHOT)
	_dave.leave()
	await _dialogue_advanced
	if _dialogue_cancelled:
		return false
	_dave.queue_free()
	_dave = null
	return true

## 出售报价由确认框决定，不等待玩家点击对白。
func show_sale_offer(message: String) -> bool:
	if is_instance_valid(_dave):
		return false
	_dialogue_cancelled = false
	_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	add_child(_dave)
	_dave.entered.connect(_dialogue_advanced.emit, CONNECT_ONE_SHOT)
	_dave.enter()
	await _dialogue_advanced
	if _dialogue_cancelled:
		return false
	_dave.talk(message)
	return true

func close_sale_offer() -> void:
	if not is_instance_valid(_dave):
		return
	var dave := _dave
	dave.clear_message()
	dave.leave()
	await dave.left
	if is_instance_valid(dave):
		dave.queue_free()
	if _dave == dave:
		_dave = null
