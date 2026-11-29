class_name DoomShroom extends Plant
## 毁灭菇

enum AnimationState {
    Idle,
    Explode
}

@export var animation_state: AnimationState = AnimationState.Idle

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0 / 12.0, 15.0 / 12.0)
    animation_tree.set("parameters/StateMachine/Idle/TimeScale/scale", idle_time_scale)
    _apply_sleep_animation()

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_time_scale"] = idle_time_scale
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    data["animation_position"] = playback.get_current_play_position()
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data["animation_state"]
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_tree.set("parameters/StateMachine/Idle/TimeScale/scale", idle_time_scale)
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    _apply_sleep_animation()
    var tree_state := &"Explode" if animation_state == AnimationState.Explode else &"Idle"
    playback.start(tree_state, true)
    var seek_path := "parameters/StateMachine/Explode/TimeSeek/seek_request"
    if tree_state == &"Idle":
        seek_path = "parameters/StateMachine/Idle/%sTimeSeek/seek_request" % (
            "Sleep" if is_sleeping else "Idle")
    animation_tree.set(seek_path, data.get("animation_position", 0.0))

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_animation()

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request")

func _apply_sleep_animation() -> void:
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")
