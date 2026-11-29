class_name PlantUpgradeRequirementComponent extends PlantingRequirementComponent
## 替换来源独立于成品占格。香蒲消费底槽，玉米加农炮消费相邻两株。

@export var source_id: StringName
@export var source_slot: StringName = &"main"
@export var source_offsets: Array[Vector2i] = [Vector2i.ZERO]

func _init(id: StringName = &"") -> void:
	source_id = id

func save() -> Dictionary:
	return {
		"source_id": source_id,
		"source_slot": source_slot,
		"source_offsets": source_offsets.duplicate(),
	}

func restore(data: Dictionary) -> void:
	source_id = data["source_id"]
	source_slot = data["source_slot"]
	source_offsets.assign(data["source_offsets"])

func evaluate(board: Board, plan: PlantingPlan) -> StringName:
	if source_id.is_empty() or source_offsets.is_empty():
		return &"invalid_upgrade_requirement"
	for offset in source_offsets:
		var source := board.get_plant(plan.coord + offset, source_slot)
		if not is_instance_valid(source) or source.is_queued_for_deletion() or source.entity_id != source_id:
			return &"missing_upgrade_target"
		if not plan.replacements.has(source):
			plan.replacements.append(source)
	return &""
