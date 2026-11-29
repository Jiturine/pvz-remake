class_name ChilledStatus extends StatusInstance

const ANIMATION_TIMESCALE := 0.5
const CHILLED_COLOR := Color(75.0 / 255.0, 75.0 / 255.0, 1.0, 1.0)

var intensity := 1.0

func initialize(config: Dictionary) -> void:
	super.initialize(config)
	intensity = config.get("intensity", intensity)

func refresh(info: Dictionary) -> void:
	super.refresh(info)
	intensity = info.get("intensity", intensity)

func get_animation_timescale() -> float:
	return pow(ANIMATION_TIMESCALE, intensity)

func apply(target_comp: StatusComponent) -> void:
	_connect_drop_items(target_comp, _on_item_dropped.bind(target_comp))
	var character := target_comp.get_parent() as Character
	character.set_animation_timescale_modifier(effect_id, get_animation_timescale())
	if character.body:
		character.body.set_blend_multiply(effect_id, CHILLED_COLOR)
		character.body.set_blend_texture_add(effect_id, CHILLED_COLOR)

func remove(target_comp: StatusComponent) -> void:
	_disconnect_drop_items()
	var character := target_comp.get_parent() as Character
	character.remove_animation_timescale_modifier(effect_id)
	if character.body:
		character.body.remove_blend_multiply(effect_id)
		character.body.remove_blend_texture_add(effect_id)

func on_updated(target_comp: StatusComponent, _info: Dictionary) -> void:
	apply(target_comp)

func save() -> Dictionary:
	var data := super.save()
	data["intensity"] = intensity
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	intensity = data.get("intensity", intensity)


func _on_item_dropped(drop: ZombieDropItem, target_comp: StatusComponent) -> void:
	if target_comp.has_status(&"vanilla:mind_controlled"):
		return
	if drop.properties.get("vanilla:armor_type") in [&"shield", &"helmet"]:
		return
	drop.effect_layer.set_blend_multiply(&"vanilla:detached_tint", CHILLED_COLOR)
	drop.effect_layer.set_blend_texture_add(&"vanilla:detached_tint", CHILLED_COLOR)
