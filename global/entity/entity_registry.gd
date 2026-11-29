class_name EntityRegistry extends RefCounted
## 公共实体注册与创建入口；管理场景、标签及情境装配。

## 身份与标签写入后、情境修饰器执行前通知内容模块。
signal entity_instantiated(entity: Entity)

## 情境修饰器执行完成后通知内容模块。
signal entity_assembled(entity: Entity)


class EntityDefinition:
	var entity_id: StringName
	var scene: PackedScene
	var category: StringName
	var provider_id: StringName
	# 标签到提供者及值的映射；同情境中最后登记的提供者优先。
	var tag_sources: Dictionary = {}
	# 情境标签独立登记，查询时与全局标签合并。
	var scenario_tag_sources: Dictionary = {}

class ModifierDefinition:
	var modifier_id: StringName
	var priority: int
	var apply: Callable

var _definitions: Dictionary[StringName, EntityDefinition] = {}
var _modifiers: Dictionary[StringName, Array] = {}

## 从资源路径注册内置场景；路径加载失败仍由 [method register_entity] 统一校验。
func register_scene_path(entity_id: StringName, path: String, category: StringName, tags: Dictionary = {}) -> void:
	register_entity(entity_id, load(path) as PackedScene, category, tags, &"vanilla")


func register_entity(
	entity_id: StringName,
	scene: PackedScene,
	category: StringName,
	tags: Dictionary = {},
	tag_provider_id: StringName = &"definition",
) -> void:
	if entity_id.is_empty() or scene == null:
		push_error("EntityRegistry: 必须提供实体 ID 和场景。")
		return
	if _definitions.has(entity_id):
		push_error("EntityRegistry: 实体 '%s' 已注册。" % entity_id)
		return
	var definition := EntityDefinition.new()
	definition.entity_id = entity_id
	definition.scene = scene
	definition.category = category
	definition.provider_id = tag_provider_id if tag_provider_id != &"definition" else &""
	if ":" in entity_id:
		definition.provider_id = StringName(String(entity_id).get_slice(":", 0))
	_definitions[entity_id] = definition
	for tag in tags:
		register_tag(entity_id, StringName(tag), tag_provider_id, &"", tags[tag])


func unregister_entity(entity_id: StringName) -> void:
	_definitions.erase(entity_id)
	for key in _modifiers.keys():
		if String(key).begins_with("%s|" % entity_id):
			_modifiers.erase(key)


func unregister_provider(provider_id: StringName) -> void:
	if provider_id.is_empty():
		return
	var prefix := String(provider_id) + ":"
	for entity_id in _definitions.keys():
		if _definitions[entity_id].provider_id == provider_id:
			unregister_entity(entity_id)
	for key in _modifiers.keys():
		var entries: Array = _modifiers[key]
		var remaining := entries.filter(func(entry: ModifierDefinition) -> bool:
			return not String(entry.modifier_id).begins_with(prefix))
		if remaining.is_empty():
			_modifiers.erase(key)
		else:
			_modifiers[key] = remaining
	unregister_tags_by_provider(provider_id)


func get_definition(entity_id: StringName) -> EntityDefinition:
	return _definitions.get(entity_id) as EntityDefinition


## 返回当前注册的全部实体 ID，主要供调试命令和编辑器工具查询。
func get_entity_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_definitions.keys())
	result.sort()
	return result


func get_entities_in_category(category: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for definition in _definitions.values():
		if definition.category == category:
			result.append(definition.entity_id)
	return result


func register_tag(entity_id: StringName, tag: StringName, provider_id: StringName, scenario: StringName = &"", value: Variant = true) -> void:
	var definition := get_definition(entity_id)
	if definition == null or tag.is_empty() or provider_id.is_empty():
		push_error("EntityRegistry: 标签 '%s' 无效（提供者 '%s'，实体 '%s'）。" % [tag, provider_id, entity_id])
		return
	var sources: Dictionary = definition.tag_sources if scenario.is_empty() else definition.scenario_tag_sources.get_or_add(scenario, {})
	var providers: Dictionary = sources.get(tag, {})
	# 重复登记同一提供者也视为最新覆盖，注销后自动露出前一个值。
	providers.erase(provider_id)
	providers[provider_id] = value.duplicate(true) if value is Dictionary or value is Array else value
	sources[tag] = providers


func unregister_tag(entity_id: StringName, tag: StringName, provider_id: StringName, scenario: StringName = &"") -> void:
	var definition := get_definition(entity_id)
	if definition == null:
		return
	var sources: Dictionary = definition.tag_sources if scenario.is_empty() else definition.scenario_tag_sources.get(scenario, {})
	var providers: Dictionary = sources.get(tag, {})
	providers.erase(provider_id)
	if providers.is_empty():
		sources.erase(tag)
	else:
		sources[tag] = providers
	if not scenario.is_empty() and sources.is_empty():
		definition.scenario_tag_sources.erase(scenario)


func unregister_tags_by_provider(provider_id: StringName) -> void:
	for definition in _definitions.values():
		for tag in definition.tag_sources.keys():
			unregister_tag(definition.entity_id, tag, provider_id)
		for scenario in definition.scenario_tag_sources.keys():
			for tag in definition.scenario_tag_sources[scenario].keys():
				unregister_tag(definition.entity_id, tag, provider_id, scenario)


func get_tags(entity_id: StringName, scenario: StringName = &"") -> Dictionary[StringName, Variant]:
	var result: Dictionary[StringName, Variant] = {}
	var definition := get_definition(entity_id)
	if definition == null:
		return result
	for sources in [definition.tag_sources, definition.scenario_tag_sources.get(scenario, {})]:
		for tag in sources:
			var providers: Dictionary = sources[tag]
			result[StringName(tag)] = providers.values().back()
	return result.duplicate(true)

## 读取注册标签值，不创建实体；指定情境的同名标签覆盖全局标签。
func get_tag(entity_id: StringName, tag: StringName, default_value: Variant = null, scenario: StringName = &"") -> Variant:
	return get_tags(entity_id, scenario).get(tag, default_value)


func has_tag(entity_id: StringName, tag: StringName, scenario: StringName = &"") -> bool:
	return get_tags(entity_id, scenario).has(tag)


func get_entities_with_tag(tag: StringName, scenario: StringName = &"") -> Array[StringName]:
	var result: Array[StringName] = []
	for definition in _definitions.values():
		if get_tags(definition.entity_id, scenario).has(tag):
			result.append(definition.entity_id)
	result.sort()
	return result


func register_modifier(entity_id: StringName, scenario: StringName, modifier_id: StringName, modifier: Callable, priority: int = 0) -> void:
	if not _definitions.has(entity_id) or modifier_id.is_empty() or not modifier.is_valid():
		push_error("EntityRegistry: 修改器 '%s' 对实体 '%s' 无效。" % [modifier_id, entity_id])
		return
	var key := _scenario_key(entity_id, scenario)
	var entries: Array = _modifiers.get(key, [])
	for entry in entries:
		if entry.modifier_id == modifier_id:
			push_error("EntityRegistry: 修改器 '%s' 已为 '%s' 注册。" % [modifier_id, entity_id])
			return
	var definition := ModifierDefinition.new()
	definition.modifier_id = modifier_id
	definition.priority = priority
	definition.apply = modifier
	entries.append(definition)
	entries.sort_custom(func(a: ModifierDefinition, b: ModifierDefinition): return a.priority < b.priority)
	_modifiers[key] = entries


func unregister_modifier(entity_id: StringName, scenario: StringName, modifier_id: StringName) -> void:
	var key := _scenario_key(entity_id, scenario)
	var entries: Array = _modifiers.get(key, [])
	for index in range(entries.size() - 1, -1, -1):
		if entries[index].modifier_id == modifier_id:
			entries.remove_at(index)


func get_modifiers(entity_id: StringName, scenario: StringName) -> Array:
	return _modifiers.get(_scenario_key(entity_id, scenario), [])


func create(entity_id: StringName, scenario: StringName = &"") -> Entity:
	var entity := _instantiate(entity_id, false, scenario)
	if entity == null:
		return null
	# 创建可用于树外候选。修改器和装配信号只配置候选，战场逻辑在入场后启动。
	for modifier in get_modifiers(entity_id, scenario):
		modifier.apply.call(entity)
	entity_assembled.emit(entity)
	return entity

func create_without_components(entity_id: StringName) -> Entity:
	return _instantiate(entity_id, true)

func _instantiate(entity_id: StringName, remove_components: bool, scenario: StringName = &"") -> Entity:
	var definition := get_definition(entity_id)
	if definition == null:
		push_error("EntityRegistry: 未注册实体 '%s'。" % entity_id)
		return null
	var entity := definition.scene.instantiate() as Entity
	if entity == null:
		push_error("EntityRegistry: '%s' 的场景无法实例化为 Entity。" % entity_id)
		return null
	if remove_components:
		Component.remove_all_components(entity)
	entity.entity_id = entity_id
	entity.category = definition.category
	entity.set_tags(get_tags(entity_id, scenario))
	entity_instantiated.emit(entity)
	return entity

func _scenario_key(entity_id: StringName, scenario: StringName) -> StringName:
	return StringName("%s|%s" % [entity_id, scenario])
