class_name GardenPlantLoot extends GardenLoot
## 随机盆栽礼盒的植物信息、开箱表现与存档。

@export var sprite: Sprite2D
@export var opened_texture: Texture2D

var plant_id: StringName
## 发放后作为花园植物记录 ID，不写入长期领取清单。
var record_id := ZenGardenData.new_uuid()
var feedings := 3


func _ready() -> void:
	super._ready()
	if is_picked_up:
		sprite.texture = opened_texture


func save() -> Dictionary:
	var data := super.save()
	data["plant_id"] = plant_id
	data["record_id"] = record_id
	data["feedings"] = feedings
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	plant_id = data["plant_id"]
	record_id = data["record_id"]
	feedings = data["feedings"]
	if is_picked_up:
		sprite.texture = opened_texture


func setup(selected_plant: StringName) -> void:
	plant_id = selected_plant
	feedings = randi_range(3, 5)


func _grant_reward() -> Callable:
	return GardenLootRewards.grant_plant(plant_id, record_id, feedings)


func _start_pickup() -> void:
	pickup_left = 2.0 + FADE_DURATION
	sprite.texture = opened_texture
