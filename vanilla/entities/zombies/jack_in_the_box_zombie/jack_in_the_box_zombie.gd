class_name JackInTheBoxZombie extends Zombie
## 小丑僵尸

enum AnimationState {
	Idle,
	Walk,
	Eat,
	Pop,
	Death,
	Mowed
}

## 死亡动画结束时触发。
signal death_animation_end

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 碾压动画结束时触发。
signal mowed_animation_end

## 开盒动画的惊吓表现开始时触发。
signal animation_pop_surprise

## 开盒动画结束、保持末帧时触发。
signal animation_pop_end

@export var animation_state := AnimationState.Idle
@export var is_attacking := false
@export var is_mowed := false

@export var ground_node: Node2D
@export var head_group: Node2D
@export var outer_arm_upper_sprite: Sprite2D
@export var outer_arm_lower_sprite: Sprite2D
@export var box_sprite: Sprite2D
@export var box_parts: Array[Sprite2D] = []

## 掉落物的中心锚点，跟随对应部件的动画。
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D
@export var bite_particle_marker: Marker2D
@export var jack_explode_marker: Marker2D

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
	is_mowed = data.get("is_mowed", false)
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

func hide_outer_arm() -> void:
	outer_arm_upper_sprite.hide()
	outer_arm_lower_sprite.hide()

func hide_head() -> void:
	head_group.hide()

func hide_box() -> void:
	for part in box_parts:
		part.modulate.a = 0.0

func start_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

func start_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

func start_pop() -> void:
	is_attacking = false
	animation_state = AnimationState.Pop

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

func start_mowed() -> void:
	is_mowed = true
	is_attacking = false
	animation_state = AnimationState.Mowed

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()

func _on_animation_pop_surprise() -> void:
	animation_pop_surprise.emit()

func _on_animation_pop_end() -> void:
	animation_pop_end.emit()
