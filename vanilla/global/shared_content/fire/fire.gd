class_name Fire extends Entity
## 火焰效果

enum AnimationState {
	Flame,
	Done
}

@export var animation_state: AnimationState = AnimationState.Flame

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

const INITIAL_FLAME_PROGRESS := 0.25

var age := 0.0

var initial_flame_progress := INITIAL_FLAME_PROGRESS

var flame_hold_duration := -1.0

var flame_time_scale := 2.0

var done_time_scale := 2.0

signal animation_done_finished

func _on_animation_done_finished() -> void:
	animation_done_finished.emit()

func _ready() -> void:
	if not is_restoring:
		_apply_animation(animation_player.get_animation(&"Flame").length * initial_flame_progress)

func _process(delta: float) -> void:
	age += delta
	var flame_duration := _flame_duration()
	if age < flame_duration:
		return
	if animation_state == AnimationState.Flame:
		animation_state = AnimationState.Done
		_apply_animation(0.0)

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	var state_name: String = AnimationState.keys()[animation_state]
	data["animation_position"] = animation_tree.get(
		"parameters/StateMachine/%s/%s/current_position" % [state_name, state_name],
	)
	data["age"] = age
	data["initial_flame_progress"] = initial_flame_progress
	data["flame_hold_duration"] = flame_hold_duration
	data["flame_time_scale"] = flame_time_scale
	data["done_time_scale"] = done_time_scale
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	age = data.get("age", age)
	initial_flame_progress = data.get("initial_flame_progress", initial_flame_progress)
	flame_hold_duration = data.get("flame_hold_duration", flame_hold_duration)
	flame_time_scale = data.get("flame_time_scale", flame_time_scale)
	done_time_scale = data.get("done_time_scale", done_time_scale)
	animation_state = data.get("animation_state", AnimationState.Flame)
	_apply_animation(data.get("animation_position", 0.0))

## 切换动画并直接定位到动画时间，不根据已存活时间和播放倍率换算。
func _apply_animation(animation_position: float) -> void:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state_name := StringName(AnimationState.keys()[animation_state])
	animation_tree.set(
		"parameters/TimeScale/scale",
		flame_time_scale if animation_state == AnimationState.Flame else done_time_scale,
	)
	playback.start(state_name, true)
	animation_tree.set(
		"parameters/StateMachine/%s/TimeSeek/seek_request" % state_name,
		animation_position,
	)

func _flame_duration() -> float:
	if flame_hold_duration >= 0.0:
		return flame_hold_duration
	return animation_player.get_animation(&"Flame").length * (1.0 - initial_flame_progress) / flame_time_scale

func _on_done_cleanup() -> void:
	queue_free()
