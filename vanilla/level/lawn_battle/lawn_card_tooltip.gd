extends RefCounted
## 升级提示复用注册关系与种植判断，不维护植物名单。

static func battle_warning(card: Card, level: LawnBattleLevel) -> String:
	var source_id := StringName(Global.entity_registry.get_tag(
		card.card_entity, &"upgrade_from", &"", card.entity_scenario))
	if source_id.is_empty():
		return ""
	var candidate := level.planting.prepare_plant(card.card_entity, card.entity_scenario)
	if candidate == null:
		return ""
	var requirement := Component.get_comp(candidate, PlantUpgradeRequirementComponent) as PlantUpgradeRequirementComponent
	var count := requirement.source_offsets.size() if requirement != null else 1
	var can_upgrade := level.planting.has_upgrade_location(candidate)
	candidate.free()
	if can_upgrade:
		return ""
	var plant_name := Global.game.card_manager.get_card_name(source_id)
	if count == 2:
		return "需要一对%s" % plant_name
	if count > 2:
		return "需要%d株%s" % [count, plant_name]
	return "需要%s" % plant_name
