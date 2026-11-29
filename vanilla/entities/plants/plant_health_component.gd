class_name PlantHealthComponent extends HealthComponent
## 普通植物共用的生命组件

const SQUISH_VERTICAL_SCALE := 0.25

## 压扁外观保留的剩余秒数
var squished_time_left := -1.0
var _squished_body_y := 0.0

func _process(delta: float) -> void:
	if squished_time_left >= 0.0:
		squished_time_left = maxf(squished_time_left - delta, 0.0)
		if is_zero_approx(squished_time_left):
			get_parent().queue_free()
		return
	super._process(delta)

func save() -> Dictionary:
	var data := super.save()
	data["squished_time_left"] = squished_time_left
	data["squished_body_y"] = _squished_body_y
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	squished_time_left = data.get("squished_time_left", -1.0)
	_squished_body_y = data.get("squished_body_y", 0.0)
	if squished_time_left >= 0.0:
		add_post_restore(func(_context: RestoreContext) -> void: _apply_squished_visual())

## 碾压立即腾出种植格，压扁外观保留 5 秒
func squish(_source: Node = null) -> void:
	var board := (get_parent() as Entity).context as Board
	if current_health <= 0:
		return
	Global.audio_manager.play_sfx(&"chomp")
	current_health = 0
	squished_time_left = 5.0
	health_changed.emit()
	var plant := get_parent() as Plant
	_squished_body_y = plant.body.position.y * SQUISH_VERTICAL_SCALE
	var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
	var ground_z := board.get_ground_z(position_comp.position_3d)
	# 仅缩放离地高度，屋顶地面本身的高度不参与压扁。
	position_comp.position_3d.z = ground_z \
		+ (position_comp.position_3d.z - ground_z) * SQUISH_VERTICAL_SCALE
	position_comp.calc_position_2d()
	board.remove_plant_entity(plant)
	_apply_squished_visual()

func _apply_squished_visual() -> void:
	var plant := get_parent() as Plant
	plant.body.scale.y = SQUISH_VERTICAL_SCALE
	plant.body.position.y = _squished_body_y
	if plant.shadow:
		plant.shadow.hide()
	plant.animation_tree.active = false
	plant.exit_context()
	for component in plant.get_children():
		if component is Component and component != self:
			component.set_blocked(&"squished", true)
