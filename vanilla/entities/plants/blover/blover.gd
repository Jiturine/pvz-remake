class_name Blover extends Plant
## 三叶草

enum AnimationState {
	Idle,
	Blow,
	Loop
}

## Blow 动画到达吹风时点时触发。
signal on_blow_trigger

var animation_state := AnimationState.Idle

func _on_animation_blow_end() -> void:
	if animation_state != AnimationState.Blow:
		return
	animation_state = AnimationState.Loop
	_apply_animation_state(true)

func _on_blow_trigger() -> void:
	if animation_state == AnimationState.Blow:
		on_blow_trigger.emit()

## 由玩法组件请求开始吹风。
func play_blow_animation() -> void:
	animation_timescale = 20.0 / 12.0
	animation_state = AnimationState.Blow
	_apply_animation_state(true)

## 保存当前外观动画状态。
func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	return data

## 恢复外观动画状态，关卡入树后统一采样。
func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", AnimationState.Idle)
	if animation_state != AnimationState.Idle:
		animation_timescale = 20.0 / 12.0
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start([&"Idle", &"Blow", &"Loop"][animation_state], true)

func _apply_animation_state(reset: bool) -> void:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state_name := &"Idle"
	match animation_state:
		AnimationState.Blow: state_name = &"Blow"
		AnimationState.Loop: state_name = &"Loop"
	playback.travel(state_name)
	if reset:
		animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state_name, 0.0)
	animation_tree.advance(0.0)
