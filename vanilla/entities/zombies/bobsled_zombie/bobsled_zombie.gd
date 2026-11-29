class_name BobsledZombie extends Zombie
## 单个雪橇队员的本体，仅管理动画、身体部件与轨道信号。

enum AnimationState {
	Idle,
	Push,
	Jump,
	Walk,
	Eat,
	Death
}

## 死亡动画结束时触发。
signal death_animation_end

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 上车跳跃动画结束时触发。
signal jump_animation_end

@export var animation_state := AnimationState.Idle:
	set(value):
		animation_state = value
		if is_node_ready():
			_update_shadow()

@export var is_attacking := false

@export var head_group: Node2D
@export var outer_arm_group: Node2D
@export var outer_arm_lower_sprite: Sprite2D
@export var ground_node: Node2D
@export var bite_particle_marker: Marker2D

## 掉落物的中心锚点，跟随相应身体部件的动画。
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D

## 队长控制雪橇的位置
@export var bobsled_marker: Marker2D

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_update_shadow()
	_apply_death_time_scale()

func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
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
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

func hide_outer_arm() -> void:
	outer_arm_group.hide()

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

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

## 上车和死亡动画隐藏独立阴影；其他姿态仍遵循水面裁剪表现。
func _update_shadow() -> void:
	shadow.visible = animation_state not in [AnimationState.Jump, AnimationState.Death] and is_nan(bottom_clip)

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_jump_animation_end() -> void:
	jump_animation_end.emit()
