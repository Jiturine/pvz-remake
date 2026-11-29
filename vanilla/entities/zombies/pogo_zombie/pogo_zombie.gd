class_name PogoZombie extends Zombie
## 跳跳僵尸

enum AnimationState {
	Idle,
	Pogo,
	Walk,
	Eat,
	Death,
	Mowed
}

## 死亡动画结束时触发。
signal death_animation_end

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 碾压动画结束时触发。
signal mowed_animation_end

## 每轮弹跳动画开始时触发。
signal pogo_animation_start

@export var animation_state := AnimationState.Idle
@export var is_attacking := false
@export var is_mowed := false

@export var ground_node: Node2D
@export var head_group: Node2D
@export var outer_arm_upper_sprite: Sprite2D
@export var outer_arm_lower_sprite: Sprite2D
@export var pogo_parts: Array[Sprite2D] = []
@export var pogo_magnet_sprite: Sprite2D

## 掉落物的中心锚点，跟随对应部件的动画。
@export var glasses_drop_marker: Marker2D
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D
@export var bite_particle_marker: Marker2D

var has_pogo := true

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_apply_death_time_scale()

func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
	data["has_pogo"] = has_pogo
	data["is_mowed"] = is_mowed
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state := playback.get_current_node()
	data["full_animation_state"] = state
	if state not in [&"", &"Start", &"End"]:
		data["anim_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	death_time_scale = data["death_time_scale"]
	_apply_death_time_scale()
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", is_attacking)
	has_pogo = data["has_pogo"]
	_update_pogo_visual()
	is_mowed = data["is_mowed"]
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

## 隐藏断裂后的外侧手臂。
func hide_outer_arm() -> void:
	outer_arm_upper_sprite.hide()
	outer_arm_lower_sprite.hide()

func hide_head() -> void:
	head_group.hide()

func start_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

func start_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

func start_pogo() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Pogo

func break_pogo() -> void:
	has_pogo = false
	_update_pogo_visual()
	is_attacking = false
	animation_state = AnimationState.Walk

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

func start_mowed() -> void:
	is_mowed = true
	is_attacking = false
	animation_state = AnimationState.Mowed

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _update_pogo_visual() -> void:
	for part in pogo_parts:
		part.modulate.a = 1.0 if has_pogo else 0.0

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()

func _on_pogo_animation_start() -> void:
	pogo_animation_start.emit()

func setup_almanac_preview() -> void:
	super.setup_almanac_preview()
	_start_preview_bounce()

## 持杆预览直接弹跳，不受街道等待标记限制。
func show_street_preview() -> void:
	animation_state = AnimationState.Pogo
	is_idle = false
	_start_preview_bounce()

func _start_preview_bounce() -> void:
	var rest_y := body.position.y
	var update_height := func(phase: float) -> void:
		# 原版普通跳跃为 80 个逻辑帧，最低 9 像素，额外跳高 40 像素。
		var horizontal := 2.0 * phase - 1.0
		body.position.y = rest_y - 9.0 - 40.0 * (1.0 - horizontal * horizontal)
	update_height.call(0.0)
	create_tween().set_loops().tween_method(update_height, 0.0, 1.0, 0.8)
