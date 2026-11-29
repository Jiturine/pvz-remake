class_name ButteredStatus extends StatusInstance

const VISUAL := preload("res://vanilla/status/butter/butter_status_visual.tscn")
const VISUAL_NAME := &"ButteredStatusVisual"

func apply(target_comp: StatusComponent) -> void:
	var character := target_comp.get_parent() as Character
	character.set_animation_timescale_modifier(effect_id, 0.0)
	var movement_comp := Component.get_comp(character, MovementComponent)
	if movement_comp: movement_comp.set_blocked(effect_id, true)
	var attack_comp := Component.get_comp(character, AttackComponent)
	if attack_comp: attack_comp.set_blocked(effect_id, true)
	if character is BalloonZombie:
		(character as BalloonZombie).set_propeller_spinning(false)
	# Marker 只决定贴图位置；未配置时仍保留上面的定身效果。
	if character is Zombie and (character as Zombie).butter_marker:
		var visual := VISUAL.instantiate() as ButterStatusVisual
		visual.name = VISUAL_NAME
		(character as Zombie).butter_marker.add_child(visual)

func remove(target_comp: StatusComponent) -> void:
	var character := target_comp.get_parent() as Character
	character.remove_animation_timescale_modifier(effect_id)
	var movement_comp := Component.get_comp(character, MovementComponent)
	if movement_comp: movement_comp.set_blocked(effect_id, false)
	var attack_comp := Component.get_comp(character, AttackComponent)
	if attack_comp: attack_comp.set_blocked(effect_id, false)
	if character is BalloonZombie:
		var statuses_comp := Component.require_comp(character, StatusComponent) as StatusComponent
		(character as BalloonZombie).set_propeller_spinning(not statuses_comp.has_status(&"vanilla:frozen"))
	if character is Zombie and (character as Zombie).butter_marker:
		var visual := (character as Zombie).butter_marker.get_node_or_null(NodePath(VISUAL_NAME))
		if visual:
			visual.get_parent().remove_child(visual)
			visual.queue_free()
