class_name ZombieDamage extends RefCounted
## 防具承伤辅助接口

## 防具有先后承伤顺序，默认先前置盾牌、后头盔
static func get_armor_layers(character: Node) -> Array[ZombieArmorComponent]:
	var layers: Array[ZombieArmorComponent] = []
	for shield_pass in [true, false]:
		for child in character.get_children():
			var armor_comp := child as ZombieArmorComponent
			if armor_comp != null and (armor_comp.armor_layer == &"front_shield") == shield_pass:
				layers.append(armor_comp)
	return layers

## 结算结果中的 body_damage 为交给调用者的本体伤害
static func resolve_armor(damage: int, info: Dictionary, layers: Array[ZombieArmorComponent]) -> Dictionary:
	var result := {"body_damage": damage}
	for armor_comp in layers:
		var incoming_damage: int = result["body_damage"]
		if incoming_damage <= 0 or not armor_comp.can_absorb_damage(info):
			continue
		result["damaged_armor"] = armor_comp
		result["hit_layer"] = armor_comp.armor_layer
		result["body_damage"] = armor_comp.absorb_damage(incoming_damage, info)
		if info.get("stop_at_armor", false):
			result["body_damage"] = 0
			return result
		if armor_comp.armor_layer == &"front_shield" and info.get("armor_mode", &"normal") == &"hit_front_shield_and_body":
			result["body_damage"] = incoming_damage
	return result

static func get_total_armor_health(layers: Array[ZombieArmorComponent]) -> int:
	var total := 0
	for armor_comp in layers:
		total += armor_comp.current_armor_health
	return total
