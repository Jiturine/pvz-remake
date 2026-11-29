class_name ComponentRegistry extends RefCounted

# 稳定组件 ID 到组件脚本的映射。
var _scripts_by_id: Dictionary[StringName, Script] = {}

# 组件脚本到稳定组件 ID 的反向映射。
var _ids_by_script: Dictionary[Script, StringName] = {}


func register_component(component_id: StringName, component_script: Script) -> void:
	if component_id.is_empty():
		push_error("ComponentRegistry: component_id 不能为空。")
		return
	if component_script == null:
		push_error("ComponentRegistry: '%s' 的脚本为空。" % component_id)
		return

	var existing_script := _scripts_by_id.get(component_id) as Script
	if existing_script != null and existing_script != component_script:
		push_error("ComponentRegistry: 组件 ID '%s' 已注册。" % component_id)
		return

	var existing_id := _ids_by_script.get(component_script, StringName()) as StringName
	if not existing_id.is_empty() and existing_id != component_id:
		push_error("ComponentRegistry: 脚本 '%s' 已注册为 '%s'。" % [component_script.resource_path, existing_id])
		return

	_scripts_by_id[component_id] = component_script
	_ids_by_script[component_script] = component_id


func unregister_component(component_id: StringName) -> void:
	var component_script := _scripts_by_id.get(component_id) as Script
	if component_script == null:
		return
	_scripts_by_id.erase(component_id)
	_ids_by_script.erase(component_script)


func unregister_provider(provider_id: StringName) -> void:
	var prefix := String(provider_id) + ":"
	for component_id in _scripts_by_id.keys():
		if String(component_id).begins_with(prefix):
			unregister_component(component_id)


func has_component(component_id: StringName) -> bool:
	return _scripts_by_id.has(component_id)


func get_component_id(target_comp: Component) -> StringName:
	if target_comp == null:
		return StringName()
	var component_script := target_comp.get_script() as Script
	return _ids_by_script.get(component_script, StringName()) as StringName


func create_component(component_id: StringName) -> Component:
	var component_script := _scripts_by_id.get(component_id) as Script
	if component_script == null:
		push_error("ComponentRegistry: 未注册组件 ID '%s'。" % component_id)
		return null
	var created_comp := component_script.new() as Component
	if created_comp == null:
		push_error("ComponentRegistry: '%s' 无法实例化为 Component。" % component_id)
	return created_comp
