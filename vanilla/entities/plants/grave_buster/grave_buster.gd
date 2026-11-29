class_name GraveBuster extends Plant
## 墓碑吞噬者

enum AnimationState { Landing, Eating }

## 在入场的伸长动画结束时
signal landing_finished

@export var animation_state := AnimationState.Landing

var landing_time_scale := 0.0

func _ready() -> void:
    if landing_time_scale <= 0.0:
        landing_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_tree.set("parameters/StateMachine/Land/TimeScale/scale", landing_time_scale)

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["landing_time_scale"] = landing_time_scale
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    data["animation_position"] = playback.get_current_play_position()
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", animation_state)
    landing_time_scale = data.get("landing_time_scale", landing_time_scale)
    animation_tree.set("parameters/StateMachine/Land/TimeScale/scale", landing_time_scale)
    var state := &"Land" if animation_state == AnimationState.Landing else &"Idle"
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.start(state, true)
    animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state,
        data.get("animation_position", 0.0))

# Land 末帧同步状态，再通知组件开始吞噬
func _on_landing_finished() -> void:
    animation_state = AnimationState.Eating
    landing_finished.emit()
