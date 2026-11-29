class_name LevelDefinition extends Resource
## 关卡的静态信息

## 关卡的唯一标识符
@export var id: StringName

## 关卡名
@export var display_name: String

## 关卡脚本
@export var level_script: Script

func get_display_name() -> String:
	return display_name

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id.is_empty():
		errors.append("关卡必须配置 ID。")
	if level_script == null or not level_script.can_instantiate():
		errors.append("关卡必须配置可实例化的脚本。")
	return errors
