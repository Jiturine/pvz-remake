class_name AdventureManager extends RefCounted
## 冒险关卡的静态信息的管理器

var definitions: Dictionary[int, AdventureLevelDefinition] = {}

## 注册一关冒险定义
func register_definition(definition: AdventureLevelDefinition) -> bool:
	if definition == null:
		push_error("AdventureManager: 不能注册空定义。")
		return false
	var errors := definition.validate()
	if not errors.is_empty():
		for error in errors:
			push_error("冒险关目录：%s" % error)
		return false
	if definitions.has(definition.level_number):
		push_error("AdventureManager: 冒险关 %s 重复注册。" % definition.get_display_name())
		return false
	for existing in definitions.values():
		if existing.id == definition.id:
			push_error("AdventureManager: 关卡身份 %s 重复注册。" % definition.id)
			return false
	definitions[definition.level_number] = definition
	return true

func get_definition(level_number: int) -> AdventureLevelDefinition:
	return definitions.get(level_number)
