class_name GreenHouse extends ZenGardenScene
## 禅境花园的温室

## 教学赠送植物可使用的槽位。
@export var tutorial_slot_ids: Array[StringName] = []


func _init() -> void:
	environment_sleeping = true


## 从场景资源读取槽位定义，进入温室前也可以查询空位。
static func free_slots(profile: PlayerProfile) -> Array[StringName]:
	var state := (load("res://vanilla/scenes/greenhouse/greenhouse.tscn") as PackedScene).get_state()
	var slot_ids: Array[StringName] = []
	for index in state.get_node_property_count(0):
		if state.get_node_property_name(0, index) == &"slot_ids":
			slot_ids.assign(state.get_node_property_value(0, index))
			break
	var occupied := profile.zen_garden.occupied_slots(&"vanilla:greenhouse")
	var result: Array[StringName] = []
	for id in slot_ids:
		if not occupied.has(id):
			result.append(id)
	return result
