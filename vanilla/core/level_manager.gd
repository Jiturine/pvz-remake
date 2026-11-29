class_name LevelManager extends RefCounted
## 统一注册静态定义，进入关卡时才创建运行实例。

var definitions: Dictionary[StringName, LevelDefinition] = {}
var current_level_id: StringName
var current_level: Level


func register_level(definition: LevelDefinition) -> void:
	assert(not definitions.has(definition.id), "关卡 ID 重复注册。")
	assert(definition.validate().is_empty(), "关卡定义无效。")
	definitions[definition.id] = definition


func get_definition(id: StringName) -> LevelDefinition:
	return definitions.get(id)


func get_level_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(definitions.keys())
	result.sort()
	return result


func has_level(id: StringName) -> bool:
	return definitions.has(id)


func create_level(id: StringName, save_data: Dictionary = {}) -> Level:
	var definition := get_definition(id)
	var instance: Variant = definition.level_script.new(definition, save_data)
	assert(instance is Level, "关卡脚本必须继承 Level。")
	instance.lifecycle_changed.connect(_on_level_lifecycle_changed.bind(instance))
	return instance as Level


func exit_current_level() -> void:
	var previous := current_level
	if previous != null:
		previous.quit()
	if current_level == previous:
		current_level = null


func enter_level(id: StringName) -> bool:
	if not has_level(id):
		push_error("未注册关卡：%s。" % id)
		return false
	exit_current_level()
	Global.unpause()
	current_level_id = id
	var instance := create_level(id, Global.game.save_manager.restore(id))
	current_level = instance
	instance.start()
	return true


func restart_current_level() -> bool:
	return enter_level(current_level_id)


## 关卡自行结束生命周期时，由管理器撤销当前实例入口。
func _on_level_lifecycle_changed(state: Level.Lifecycle, instance: Level) -> void:
	if state != Level.Lifecycle.Exited:
		return
	instance.lifecycle_changed.disconnect(_on_level_lifecycle_changed.bind(instance))
	if current_level == instance:
		current_level = null
