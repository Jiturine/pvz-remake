class_name ImitaterCard extends Card

var imitated_entity: StringName
var imitated_card_id: StringName

func configure_target(target: NormalCard) -> void:
	card_name = "模仿者 " + target.card_name
	tooltip = target.tooltip
	_has_tooltip_override = false
	_refresh_hover_tooltip()
	set_imitater_washed(false)
	imitated_card_id = target.card_id
	imitated_entity = target.card_entity
	card_entity = target.card_entity
	entity_scenario = target.entity_scenario
	preview_scene = target.preview_scene
	base_cost = target.base_cost
	costs_sun = target.costs_sun
	cost = target.cost
	cool_down = target.cool_down
	initial_cool_down = target.initial_cool_down
	portrait.texture = target.portrait.texture
	portrait.expand_mode = target.portrait.expand_mode
	portrait.stretch_mode = target.portrait.stretch_mode
	portrait.modulate = target.portrait.modulate
	portrait.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	portrait.position = target.portrait.position
	portrait.size = target.portrait.size
	portrait.scale = target.portrait.scale
	portrait.rotation = target.portrait.rotation
	portrait.pivot_offset = target.portrait.pivot_offset
	set_imitater_washed(true)
	if is_node_ready():
		_refresh_cool_down_range()
		cost_node.text = str(cost)

func save() -> Dictionary:
	var data := super.save()
	data["imitated_entity"] = imitated_entity
	data["imitated_card_id"] = imitated_card_id
	return data


func restore(data: Dictionary) -> void:
	imitated_card_id = StringName(data["imitated_card_id"])
	if imitated_card_id.is_empty():
		super.restore(data)
		return
	var target := Global.game.card_manager.create_plant_card(imitated_card_id, &"classic")
	var valid_target := target is NormalCard
	if valid_target:
		configure_target(target as NormalCard)
	var target_name := card_name
	var target_tooltip := tooltip
	if target != null:
		target.free()
	super.restore(data)
	if valid_target:
		card_name = target_name
		tooltip = target_tooltip
		_refresh_hover_tooltip()
	imitated_entity = StringName(data["imitated_entity"])
	if not valid_target:
		set_blocked(&"missing_imitated_card", true)
