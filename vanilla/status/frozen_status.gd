class_name FrozenStatus extends StatusInstance

const VISUAL_SCENE := preload("res://vanilla/global/shared_content/ice_trap_character/ice_trap_character.tscn")
const VISUAL_NAME := &"FrozenStatusVisual"


func apply(target_comp: StatusComponent) -> void:
	_connect_drop_items(target_comp, _on_item_dropped.bind(target_comp))
	var character := target_comp.get_parent() as Character
	character.set_animation_timescale_modifier(effect_id, 0.0)
	if character is BalloonZombie:
		(character as BalloonZombie).set_propeller_spinning(false)
	var movement_comp := Component.get_comp(character, MovementComponent)
	if movement_comp:
		movement_comp.set_blocked(effect_id, true)
	var attack_comp := Component.get_comp(character, AttackComponent)
	if attack_comp:
		attack_comp.set_blocked(effect_id, true)
	var visual := VISUAL_SCENE.instantiate() as Node2D
	visual.name = VISUAL_NAME
	character.add_child(visual)


func remove(target_comp: StatusComponent) -> void:
	_disconnect_drop_items()
	var character := target_comp.get_parent() as Character
	character.remove_animation_timescale_modifier(effect_id)
	if character is BalloonZombie:
		var statuses_comp := Component.require_comp(character, StatusComponent) as StatusComponent
		(character as BalloonZombie).set_propeller_spinning(not statuses_comp.has_status(&"vanilla:buttered"))
	var movement_comp := Component.get_comp(character, MovementComponent)
	if movement_comp:
		movement_comp.set_blocked(effect_id, false)
	var attack_comp := Component.get_comp(character, AttackComponent)
	if attack_comp:
		attack_comp.set_blocked(effect_id, false)
	var visual := character.get_node(NodePath(VISUAL_NAME))
	var release_position := (visual as Node2D).global_position
	character.remove_child(visual)
	visual.queue_free()
	var board := character.context as Board
	if board != null:
		var release := Global.entity_registry.create(&"ice_trap_release") as IceTrapRelease
		board.add_effect(release, release_position + Vector2(17.5, -10.6))


func _on_item_dropped(drop: ZombieDropItem, target_comp: StatusComponent) -> void:
	if target_comp.has_status(&"vanilla:mind_controlled"):
		return
	if drop.properties.get("vanilla:armor_type") in [&"shield", &"helmet"]:
		return
	drop.effect_layer.set_blend_multiply(&"vanilla:detached_tint", ChilledStatus.CHILLED_COLOR)
	drop.effect_layer.set_blend_texture_add(&"vanilla:detached_tint", ChilledStatus.CHILLED_COLOR)
