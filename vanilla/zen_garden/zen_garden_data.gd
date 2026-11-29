class_name ZenGardenData extends RefCounted
## 禅境花园的长期数据

## 成长阶段: 幼苗、小株、中株、成熟株
enum GrowthStage {
	Sprout,
	Small,
	Medium,
	Full,
}

## 养护需求
enum Need {
	None,
	Water,
	Fertilizer,
	BugSpray,
	Music,
}

## 一株盆栽的长期状态
class PlantRecord extends RefCounted:
	## 盆栽的 UUID 唯一标识符
	var id: String = ""
	## 盆栽植物类型 ID
	var plant_id: StringName = &""
	## 花园场景的 ID
	var scene_id: StringName = &""
	## 盆栽在场景中所处槽位的 ID
	var slot_id: StringName = &""
	## 成长阶段
	var growth_stage: GrowthStage = GrowthStage.Sprout
	## 浇过水的次数
	var times_watered: int = 0
	## 每次成长所需的肥料数
	var feedings_per_grow: int = 3
	## 养护需求
	var need: Need = Need.None
	## 上次浇水时间
	var last_watered_time: int = 0
	## 上次施肥时间
	var last_fertilized_time: int = 0
	## 上次养护需求满足的时间
	var last_need_fulfilled_time: int = 0
	## 上次喂巧克力的时间。
	var last_chocolate_time: int = 0
	## 花的颜色 (若盆栽是金盏花)
	var flower_color: Color = Color.WHITE

	func save() -> Dictionary:
		return {
			"id": id,
			"plant_id": plant_id,
			"scene_id": scene_id,
			"slot_id": slot_id,
			"growth_stage": growth_stage,
			"times_watered": times_watered,
			"feedings_per_grow": feedings_per_grow,
			"need": need,
			"last_watered_time": last_watered_time,
			"last_fertilized_time": last_fertilized_time,
			"last_need_fulfilled_time": last_need_fulfilled_time,
			"last_chocolate_time": last_chocolate_time,
			"flower_color": flower_color,
		}

	func restore(data: Dictionary) -> void:
		id = data.id
		plant_id = data.plant_id
		scene_id = data.scene_id
		slot_id = data.slot_id
		growth_stage = data.growth_stage as GrowthStage
		times_watered = data.times_watered
		feedings_per_grow = data.feedings_per_grow
		need = data.need as Need
		last_watered_time = data.last_watered_time
		last_fertilized_time = data.last_fertilized_time
		last_need_fulfilled_time = data.last_need_fulfilled_time
		last_chocolate_time = int(data.get("last_chocolate_time", 0))
		flower_color = data.flower_color

var plants: Array[PlantRecord] = []

## 花园消耗品的当前持有量，键为工具 ID；未记录的消耗品视为零。
var consumables: Dictionary[StringName, int] = {}

## 蜗牛的长期状态，位置使用温室局部坐标。
var stinky_position := Vector2(-1, -1)
var stinky_last_awake := 0
var stinky_last_chocolate := 0
var stinky_seen := false
var stinky_woken := false

func save() -> Dictionary:
	var records: Array[Dictionary] = []
	for record in plants:
		records.append(record.save())
	return {
		"plants": records,
		"consumables": consumables.duplicate(),
		"stinky_position": stinky_position,
		"stinky_last_awake": stinky_last_awake,
		"stinky_last_chocolate": stinky_last_chocolate,
		"stinky_seen": stinky_seen,
		"stinky_woken": stinky_woken,
	}

func restore(data: Dictionary) -> void:
	consumables.assign(data.get("consumables", {}))
	stinky_position = data.get("stinky_position", Vector2(-1, -1))
	stinky_last_awake = int(data.get("stinky_last_awake", 0))
	stinky_last_chocolate = int(data.get("stinky_last_chocolate", 0))
	stinky_seen = bool(data.get("stinky_seen", false))
	stinky_woken = bool(data.get("stinky_woken", false))
	plants.clear()
	for value in data.plants:
		var record := PlantRecord.new()
		record.restore(value)
		plants.append(record)

func create_plant(plant_id: StringName, scene_id: StringName, slot_id: StringName,
		growth_stage: GrowthStage = GrowthStage.Sprout, feedings_per_grow: int = 3,
		flower_color: Color = Color.WHITE) -> PlantRecord:
	if occupied_slots(scene_id).has(slot_id):
		return null
	var record := PlantRecord.new()
	record.growth_stage = growth_stage
	record.feedings_per_grow = feedings_per_grow
	record.flower_color = flower_color
	record.id = new_uuid()
	while find_plant(record.id) != null:
		record.id = new_uuid()
	record.plant_id = plant_id
	record.scene_id = scene_id
	record.slot_id = slot_id
	plants.append(record)
	return record


func remove_plant(id: String) -> void:
	var record := find_plant(id)
	if record != null:
		plants.erase(record)


static func new_uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]


func find_plant(id: String) -> PlantRecord:
	for record in plants:
		if record.id == id:
			return record
	return null


func occupied_slots(scene_id: StringName) -> Dictionary:
	var result := {}
	for record in plants:
		if StringName(record.scene_id) == scene_id:
			result[StringName(record.slot_id)] = record.id
	return result


func move_plant(record: PlantRecord, scene_id: StringName, slot_id: StringName) -> bool:
	if not plants.has(record) or occupied_slots(scene_id).has(slot_id):
		return false
	record.scene_id = scene_id
	record.slot_id = slot_id
	return true
