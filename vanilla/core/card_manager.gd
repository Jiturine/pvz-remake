class_name CardManager extends RefCounted
## 卡片管理器

class CardDefinition:
	var card_id: StringName
	var scene: PackedScene
	var card_name: String
	var tooltip: String

class ModifierDefinition:
	var modifier_id: StringName
	var priority: int
	var apply: Callable

var _definitions: Dictionary[StringName, CardDefinition] = {}
var _modifiers: Dictionary[StringName, Array] = {}
var _default_arrangement: Dictionary[int, StringName] = {}

func register_plant_card(card_id: StringName, scene: PackedScene, card_name: String = "", tooltip: String = "") -> void:
	if card_id.is_empty() or scene == null:
		push_error("CardManager: 必须提供卡牌 ID 和场景。")
		return
	if _definitions.has(card_id):
		push_error("CardManager: 卡牌 '%s' 已注册。" % card_id)
		return
	var definition := CardDefinition.new()
	definition.card_id = card_id
	definition.scene = scene
	definition.card_name = card_name
	definition.tooltip = tooltip
	_definitions[card_id] = definition

func unregister_plant_card(card_id: StringName) -> void:
	_definitions.erase(card_id)
	for index in _default_arrangement.keys():
		if _default_arrangement[index] == card_id:
			_default_arrangement.erase(index)
	for key in _modifiers.keys():
		if String(key).begins_with("%s|" % card_id):
			_modifiers.erase(key)

func unregister_provider(provider_id: StringName) -> void:
	if provider_id.is_empty():
		return
	var prefix := String(provider_id) + ":"
	for card_id in _definitions.keys():
		if String(card_id).begins_with(prefix):
			unregister_plant_card(card_id)
	for key in _modifiers.keys():
		var entries: Array = _modifiers[key]
		var remaining := entries.filter(func(entry: ModifierDefinition) -> bool:
			return not String(entry.modifier_id).begins_with(prefix))
		if remaining.is_empty():
			_modifiers.erase(key)
		else:
			_modifiers[key] = remaining

func register_modifier(
	card_id: StringName,
	scenario: StringName,
	modifier_id: StringName,
	modifier: Callable,
	priority: int = 0,
) -> void:
	if not _definitions.has(card_id) or scenario.is_empty() or modifier_id.is_empty() or not modifier.is_valid():
		push_error("CardManager: 修改器 '%s' 对卡牌 '%s' 无效。" % [modifier_id, card_id])
		return
	var key := _modifier_key(card_id, scenario)
	var entries: Array = _modifiers.get(key, [])
	for entry in entries:
		if entry.modifier_id == modifier_id:
			push_error("CardManager: 修改器 '%s' 已为卡牌 '%s' 的场景 '%s' 注册。" % [modifier_id, card_id, scenario])
			return
	var definition := ModifierDefinition.new()
	definition.modifier_id = modifier_id
	definition.priority = priority
	definition.apply = modifier
	entries.append(definition)
	entries.sort_custom(func(a: ModifierDefinition, b: ModifierDefinition): return a.priority < b.priority)
	_modifiers[key] = entries


func unregister_modifier(card_id: StringName, scenario: StringName, modifier_id: StringName) -> void:
	var key := _modifier_key(card_id, scenario)
	var entries: Array = _modifiers.get(key, [])
	for index in range(entries.size() - 1, -1, -1):
		if entries[index].modifier_id == modifier_id:
			entries.remove_at(index)

func create_plant_card(card_id: StringName, scenario: StringName) -> Card:
	var definition := _definitions.get(card_id) as CardDefinition
	if definition == null:
		push_error("CardManager: 未注册卡牌 '%s'。" % card_id)
		return null
	var card := definition.scene.instantiate() as Card
	if card == null:
		push_error("CardManager: '%s' 的场景无法实例化为 Card。" % card_id)
		return null
	card.card_id = card_id
	card.card_name = definition.card_name
	card.tooltip = definition.tooltip
	for modifier in _modifiers.get(_modifier_key(card_id, scenario), []):
		modifier.apply.call(card)
	if card.card_entity.is_empty():
		push_error("CardManager: 卡牌 '%s' 未配置场景 '%s' 对应的实体。" % [card_id, scenario])
		card.free()
		return null
	if card.base_cost < 0:
		card.base_cost = card.cost
	card.cost = card.base_cost if card.costs_sun else 0
	return card

## 创建复制指定白卡的模仿者种子包。
func create_imitater_card(target_card_id: StringName, scenario: StringName) -> ImitaterCard:
	var target := create_plant_card(target_card_id, scenario)
	if not target is NormalCard:
		if target: target.free()
		return null
	var card := create_plant_card(&"imitater", scenario) as ImitaterCard
	if card != null:
		card.configure_target(target as NormalCard)
	target.free()
	return card

func register_default_arrangement(arrangement: Dictionary[int, StringName]) -> void:
	_default_arrangement = arrangement

func get_default_arrangement() -> Dictionary:
	return _default_arrangement

func has_card(card_id: StringName) -> bool:
	return _definitions.has(card_id)

func get_card_name(card_id: StringName) -> String:
	var definition := _definitions.get(card_id) as CardDefinition
	return definition.card_name if definition != null and not definition.card_name.is_empty() else String(card_id)

func _modifier_key(card_id: StringName, scenario: StringName) -> StringName:
	return StringName("%s|%s" % [card_id, scenario])
