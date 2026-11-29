class_name WheelBarrowBank extends ZenToolBank
## 独轮车工具架

@export var stored_cargo: Node2D
@export var cursor_cargo: Node2D
@export var flower_pot_scene: PackedScene
@export var water_pot_scene: PackedScene

var _cargo: ZenGardenData.PlantRecord

func _init() -> void:
	tool_id = &"wheel_barrow"

## 为工具栏与鼠标各自设置展示实例
func set_cargo(record: ZenGardenData.PlantRecord) -> void:
	if record == _cargo:
		return
	_cargo = record
	for host in [stored_cargo, cursor_cargo]:
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
	stored_tool.position = Vector2(-7, 4 if record != null else -3)
	cursor_draw_offset = Vector2(-20, -23 if record != null else -30)
	if record == null:
		return
	for host in [stored_cargo, cursor_cargo]:
		_create_cargo(host, record)

func _create_cargo(host: Node2D, record: ZenGardenData.PlantRecord) -> void:
	var plant_scale := 1.0
	match record.growth_stage:
		ZenGardenData.GrowthStage.Small:
			plant_scale = 0.5
		ZenGardenData.GrowthStage.Medium:
			plant_scale = 0.75
	var plant: Plant
	var aquatic := false
	if record.growth_stage != ZenGardenData.GrowthStage.Sprout:
		plant = Global.entity_registry.create(record.plant_id, &"garden") as Plant
		var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
		garden_comp.bind_record(record)
		garden_comp.disable()
		aquatic = garden_comp.aquatic
	var pot := (water_pot_scene if aquatic else flower_pot_scene).instantiate() as Node2D
	host.add_child(pot)
	pot.set_happy(false)
	var anchor: Vector2 = host.to_local(pot.plant_marker.global_position)
	if plant != null:
		host.add_child(plant)
		plant.position = anchor
		plant.setup_almanac_preview()
		if plant.shadow:
			plant.shadow.hide()
		plant.set_display_scale(plant_scale)
	else:
		var sprout := Global.entity_registry.create(&"sprout") as GardenSprout
		host.add_child(sprout)
		sprout.position = anchor
		sprout.show_idle()
