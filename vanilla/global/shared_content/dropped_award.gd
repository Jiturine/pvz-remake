class_name DroppedAward extends Entity
## 普通掉落奖励

signal picked_up
signal pickup_animation_finished

var _pickup_tween: Tween

@export var button: Button

@export var pickup_glow: Sprite2D

@export var pickup_arrow: Sprite2D

var is_picked_up := false

var pickup_sfx: StringName = &"seedlift"

var _hint_tween: Tween
var _arrow_start_y := 0.0

func _ready() -> void:
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	button.pressed.connect(collect)
	button.disabled = is_picked_up
	_arrow_start_y = pickup_arrow.position.y
	set_pickup_hint_visible(not is_picked_up)


func save() -> Dictionary:
	var data := super.save()
	data["picked_up"] = is_picked_up
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	is_picked_up = data["picked_up"]

func set_pickup_hint_visible(value: bool) -> void:
	if _hint_tween:
		_hint_tween.kill()
	if pickup_glow:
		pickup_glow.visible = value
	pickup_arrow.visible = value
	pickup_arrow.position.y = _arrow_start_y
	if not value:
		return
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(pickup_arrow, "position:y", _arrow_start_y + 10.0, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_property(pickup_arrow, "position:y", _arrow_start_y, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func collect() -> void:
	if is_picked_up:
		return
	is_picked_up = true
	button.disabled = true
	set_pickup_hint_visible(false)
	Global.audio_manager.play_sfx(pickup_sfx)
	_play_pickup()
	picked_up.emit()

func _play_pickup() -> void:
	var glow := Global.entity_registry.create(&"award_pickup", &"classic")
	add_child(glow)
	glow.position = Vector2.ZERO
	var starburst := Global.entity_registry.create(&"starburst", &"classic") as Node2D
	starburst.top_level = true
	starburst.position = global_position
	starburst.z_as_relative = false
	starburst.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	add_child(starburst)
	var viewport := get_viewport()
	var screen_target := Vector2(viewport.get_visible_rect().size.x * 0.5,
		viewport.get_visible_rect().size.y / 3.0)
	var world_target := viewport.get_canvas_transform().affine_inverse() * screen_target
	_pickup_tween = create_tween().set_parallel()
	_pickup_tween.tween_property(self, "global_position", world_target, 3.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "scale", Vector2.ONE * 2.0, 4.0) \
		.from(Vector2.ONE * 1.01).set_custom_interpolator(func(progress: float) -> float:
			return smoothstep(0.0, 1.0, smoothstep(0.0, 1.0, progress)))
	_pickup_tween.finished.connect(func(): pickup_animation_finished.emit(), CONNECT_ONE_SHOT)
