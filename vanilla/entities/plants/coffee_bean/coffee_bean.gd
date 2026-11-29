class_name CoffeeBean extends Plant
## 咖啡豆本体

enum AnimationState {
    Idle, 
    Crumble 
}

## 当前动画状态。
@export var animation_state: AnimationState = AnimationState.Idle

## 碎裂动画播放结束时发出。
signal crumble_finished

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    if animation_tree.active:
        var state_name := &"Crumble" if animation_state == AnimationState.Crumble else &"Idle"
        data["animation_position"] = animation_tree.get(
            "parameters/StateMachine/%s/%s/current_position" % [state_name, state_name])
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", animation_state)
    if animation_state == AnimationState.Crumble and shadow:
        shadow.hide()
    var state_name := &"Crumble" if animation_state == AnimationState.Crumble else &"Idle"
    var playback := animation_tree.get(
        "parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.start(state_name, true)
    animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state_name,
        data.get("animation_position", 0.0))

## 播放开始唤醒时的碎裂动画，蘑菇是否清醒由玩法组件决定。
func start_crumble() -> void:
    animation_state = AnimationState.Crumble

func _on_crumble_finished() -> void:
    crumble_finished.emit()
