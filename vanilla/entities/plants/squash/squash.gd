class_name Squash extends Plant

enum AnimationState {
    Idle,
    LookLeft,
    LookRight,
    JumpUp,
    JumpDown
}

@export var animation_state: AnimationState = AnimationState.Idle

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_time_scale"] = idle_time_scale
    if animation_tree.active:
        var playback := animation_tree.get(
            "parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        data["animation_position"] = playback.get_current_play_position()
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", AnimationState.Idle)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    var state_name: StringName = [&"Idle", &"LookLeft", &"LookRight", &"JumpUp", &"JumpDown"][animation_state]
    playback.stop()
    playback.start(state_name, true)
    var seek_position: float = data.get("animation_position", -1.0)
    if seek_position >= 0.0:
        animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state_name, seek_position)
