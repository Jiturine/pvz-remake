class_name Imp extends Zombie
## 小鬼僵尸

enum AnimationState {
	Thrown,
	Land,
	Walk,
	Eat,
	Death,
	Idle,
}

signal death_animation_end
signal eat_animation_trigger
signal land_animation_end

@export var animation_state := AnimationState.Idle
@export var is_attacking := false

@export var ground_node: Node2D
@export var bite_particle_marker: Marker2D

## 掉落物的中心锚点，跟随对应部件的动画。
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	if is_restoring:
		return
	death_time_scale = randf_range(2.0, 2.5)
	is_idle = false
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(AnimationState.keys()[animation_state], true)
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


func start_attack() -> void:
	is_attacking = true
	animation_state = AnimationState.Eat

func start_walk() -> void:
	is_attacking = false
	animation_state = AnimationState.Walk

func start_thrown() -> void:
	# 巨人投出的小鬼只使用普通呻吟，倒计时在抛出时初始化。
	_groan_time = randi_range(300, 400) / 100.0
	_brains_variant = false
	is_attacking = false
	animation_state = AnimationState.Thrown
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Thrown", true)

func start_land() -> void:
	is_attacking = false
	animation_state = AnimationState.Land
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.travel(&"Land")

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_land_animation_end() -> void:
	land_animation_end.emit()
