class_name MindControlledStatus extends StatusInstance

const MIND_CONTROLLED_COLOR := Color(128.0 / 255.0, 64.0 / 255.0, 192.0 / 255.0, 1.0)

var original_faction := Character.Faction.Zombie
var original_direction := Character.LEFT
var _captured := false

func apply(target_comp: StatusComponent) -> void:
	_connect_drop_items(target_comp, _on_item_dropped)
	var character := target_comp.get_parent() as Character
	if not _captured:
		original_faction = character.faction
		original_direction = character.direction
		_captured = true
	character.faction = Character.Faction.Plant
	character.body.set_blend_multiply(effect_id, MIND_CONTROLLED_COLOR)
	character.body.set_blend_texture_add(effect_id, MIND_CONTROLLED_COLOR)
	character.direction = Character.RIGHT

func remove(target_comp: StatusComponent) -> void:
	_disconnect_drop_items()
	var character := target_comp.get_parent() as Character
	character.faction = original_faction
	character.body.remove_blend_multiply(effect_id)
	character.body.remove_blend_texture_add(effect_id)
	character.direction = original_direction

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"original_faction": original_faction,
		"original_direction": original_direction,
		"captured": _captured,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	original_faction = data["original_faction"]
	original_direction = data["original_direction"]
	_captured = data["captured"]


func _on_item_dropped(drop: ZombieDropItem) -> void:
	if drop.properties.get("vanilla:armor_type") in [&"shield", &"helmet"]:
		return
	drop.effect_layer.set_blend_multiply(&"vanilla:detached_tint", MIND_CONTROLLED_COLOR)
	drop.effect_layer.set_blend_texture_add(&"vanilla:detached_tint", MIND_CONTROLLED_COLOR)
