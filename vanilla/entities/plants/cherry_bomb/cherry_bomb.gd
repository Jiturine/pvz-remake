class_name CherryBomb extends Plant
## 樱桃炸弹

enum AnimationState {
	Idle,
	Explode,
}

## 当前动画状态。
@export var animation_state := AnimationState.Idle

@export var powie_marker: Marker2D

## 当前实例随机得到的爆炸动画播放倍率；负数表示尚未初始化。
var explode_time_scale := -1.0

func _ready() -> void:
	if explode_time_scale <= 0.0:
		explode_time_scale = randf_range(10.0, 15.0) / 30.0
	animation_tree.set("parameters/StateMachine/Explode/TimeScale/scale", explode_time_scale)

## 播放爆炸准备动画。
func start_explode_animation() -> void:
	animation_state = AnimationState.Explode

## 保存爆炸动画的状态、播放倍率和当前位置。
func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["explode_time_scale"] = explode_time_scale
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["animation_position"] = playback.get_current_play_position()
	return data

## 恢复爆炸动画，并在节点关联完成后定位到保存帧。
func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	explode_time_scale = data.get("explode_time_scale", explode_time_scale)
	animation_tree.set("parameters/StateMachine/Explode/TimeScale/scale", explode_time_scale)
	var state_name := StringName(AnimationState.keys()[animation_state])
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state_name, true)
	animation_tree.set(
		"parameters/StateMachine/%s/TimeSeek/seek_request" % state_name,
		data.get("animation_position", 0.0),
	)
