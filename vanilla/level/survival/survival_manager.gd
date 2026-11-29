class_name SurvivalManager extends RefCounted
## 生存模式关卡的静态信息的管理器

var definitions: Dictionary[StringName, SurvivalLevelDefinition] = {}

func register_definition(definition: SurvivalLevelDefinition) -> bool:
	if definition == null:
		push_error("SurvivalManager: 不能注册空定义。")
		return false
	var errors := definition.validate()
	if not errors.is_empty():
		for error in errors:
			push_error("生存关目录：%s" % error)
		return false
	if definitions.has(definition.id):
		push_error("SurvivalManager: 生存关 %s 重复注册。" % definition.id)
		return false
	definitions[definition.id] = definition
	return true

func get_definition(id: StringName) -> SurvivalLevelDefinition:
	return definitions.get(id)

## 奖杯只由有限关卡的完成记录计算。
func get_trophy_count(profile: PlayerProfile) -> int:
	var count := 0
	for definition in definitions.values():
		if definition.flag_goal > 0 and profile.survival_records.get(definition.id, 0) >= definition.flag_goal:
			count += 1
	return count
