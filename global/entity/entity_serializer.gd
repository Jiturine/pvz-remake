class_name EntitySerializer extends RefCounted
## 组件集合的存档与结构重建；先创建全部组件，再恢复各自数据。

static func save_components(node: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for child in node.get_children():
		if not child is Component:
			continue
		var saved_comp := child as Component
		var component_id := Global.component_registry.get_component_id(saved_comp)
		if component_id.is_empty():
			push_error("Component: 未注册的组件 '%s' 无法保存。" % saved_comp.get_class())
			continue
		var comp_data := saved_comp.save()
		result.append({
			"component_id": component_id,
			# 临时 blocker 由对应状态在 post_restore 中重建；这里只保存组件
			# 自身的开关意图，否则冰冻中保存会让组件解冻后仍永久关闭。
			"enabled": saved_comp.is_enabled_requested(),
			"data": comp_data,
		})
	if node is Entity:
		result.append_array((node as Entity).retained_component_data.duplicate(true))
	return result

static func restore_components(node: Node, components_data: Array) -> void:
	var restored: Array[Dictionary] = []
	if node is Entity:
		(node as Entity).retained_component_data.clear()
	# 必须先创建完整结构，避免某组件恢复时找不到排在它后面的依赖组件。
	for comp_entry in components_data:
		var component_id: StringName = comp_entry.get("component_id", StringName())
		if component_id.is_empty():
			push_error("Component: 存档条目缺少 component_id。")
			continue
		if not Global.component_registry.has_component(component_id):
			if node is Entity:
				(node as Entity).retained_component_data.append(comp_entry.duplicate(true))
			push_warning("缺失组件 %s，其存档数据保留但逻辑不运行。" % component_id)
			continue
		var restored_comp := Global.component_registry.create_component(component_id)
		if restored_comp == null:
			continue
		restored_comp.restore_enabled_state(comp_entry["enabled"])
		node.add_child(restored_comp)
		restored.append({"component": restored_comp, "data": comp_entry["data"]})

	for item in restored:
		(item.component as Component).restore(item.data)
