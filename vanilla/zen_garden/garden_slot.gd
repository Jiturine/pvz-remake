class_name GardenSlot extends Marker2D
## 花园一个盆栽的可点击槽位

## 槽位的唯一标识符
@export var slot_id: StringName

## 槽位植物可点击交互的区域
@export var hit_area: TextureRect

## 部分场景槽位的外围阴影
@export var placement_shadow: Sprite2D

var plant: Plant
var sprout: GardenSprout
var pot: Node2D
var _pot_entity_id: StringName

signal clicked


func show_placement_hint(value: bool) -> void:
	placement_shadow.visible = value


func show_plant(value: Plant) -> void:
	plant = value
	hit_area.show()
	z_index = floori(position.y)
	var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
	_update_pot(garden_comp)
	var anchor: Vector2 = pot.plant_marker.global_position if pot != null else global_position
	plant.z_index = 1
	if plant.get_parent() != self:
		add_child(plant)
	plant.global_position = anchor

func refresh_plant_visual() -> void:
	var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
	_update_pot(garden_comp)
	var size := 1.0
	match garden_comp.get_growth_stage():
		ZenGardenData.GrowthStage.Small: size = 0.5
		ZenGardenData.GrowthStage.Medium: size = 0.75
	plant.set_display_scale(size)
	if pot != null:
		pot.set_happy(garden_comp.enabled and garden_comp.is_happy())
		if pot is GardenFlowerPot:
			(pot as GardenFlowerPot).set_watered(garden_comp.has_watered_soil())
	garden_comp.refresh_happy_sparks()
	if garden_comp.get_growth_stage() == ZenGardenData.GrowthStage.Sprout:
		plant.body.hide()
		if sprout == null:
			sprout = Global.entity_registry.create(&"sprout") as GardenSprout
			add_child(sprout)
			sprout.global_position = plant.global_position
			sprout.z_index = plant.z_index
			sprout.show_idle()
	else:
		plant.body.show()
		if sprout != null:
			remove_child(sprout)
			sprout.queue_free()
			sprout = null

func _update_pot(garden_comp: GardenComponent) -> void:
	var next_id := &""
	if garden_comp.has_pot():
		next_id = &"garden_water_pot" if garden_comp.uses_water_pot() else &"garden_flower_pot"
	if next_id == _pot_entity_id:
		return
	var next_pot: Entity
	if not next_id.is_empty():
		next_pot = Global.entity_registry.create(next_id)
		if next_pot == null:
			return
	if pot != null:
		remove_child(pot)
		pot.queue_free()
		pot = null
	_pot_entity_id = next_id
	pot = next_pot
	if pot != null:
		add_child(pot)
	if plant.get_parent() == self:
		plant.global_position = pot.plant_marker.global_position if pot != null else global_position


func clear() -> void:
	for node in [plant, sprout, pot]:
		if node != null:
			remove_child(node)
			node.queue_free()
	plant = null
	sprout = null
	pot = null
	_pot_entity_id = &""
	hit_area.hide()


func contains_point(point: Vector2) -> bool:
	return hit_area.get_rect().has_point(to_local(point))


func _on_hit_area_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
		hit_area.accept_event()
