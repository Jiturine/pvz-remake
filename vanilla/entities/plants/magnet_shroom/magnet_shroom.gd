class_name MagnetShroom extends Plant
## 磁力菇

enum AnimationState { 
    Idle, 
    Shooting, 
    NonactiveIdle 
}

@export var item_marker: Marker2D

var animation_state := AnimationState.Idle

var idle_time_scale := 0.0

signal shooting_finished

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
    _apply_sleep_animation()

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_time_scale"] = idle_time_scale
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        data["animation_tree_state"] = playback.get_current_node()
        data["animation_position"] = playback.get_current_play_position()
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", AnimationState.Idle)
    idle_time_scale = data.get("idle_time_scale", 1.0)
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    var state: StringName = data.get("animation_tree_state", &"Idle")
    _apply_sleep_animation()
    playback.start(state, true)
    var paths := {&"Idle": &"parameters/StateMachine/Idle/IdleTimeSeek/seek_request", &"Shooting": &"parameters/StateMachine/Shooting/TimeSeek/seek_request", &"NonactiveIdle": &"parameters/StateMachine/NonactiveIdle/TimeSeek/seek_request"}
    var seek_path: StringName = paths.get(state, StringName())
    if not seek_path.is_empty(): animation_tree.set(seek_path, data.get("animation_position", 0.0))

func play_shooting() -> void:
    animation_state = AnimationState.Shooting
    
func become_ready() -> void:
    animation_state = AnimationState.Idle

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request")

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_animation()

func _apply_sleep_animation() -> void:
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")

func _on_shooting_finished() -> void:
    animation_state = AnimationState.NonactiveIdle
    shooting_finished.emit()
