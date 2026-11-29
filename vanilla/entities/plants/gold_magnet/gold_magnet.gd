class_name GoldMagnet extends Plant
## 吸金磁

var idle_time_scale := 0.0

enum AnimationState { 
    Idle,
    Attract 
}

var animation_state := AnimationState.Idle

## 吸取动画到达钱币开始移动的帧时发出。
signal animation_attract

## 吸取动画播放结束时发出。
signal animation_attract_end

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    data["animation_state"] = animation_state
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        var state: StringName = playback.get_current_node()
        if state in [&"Idle", &"Attract"]:
            data["animation_tree_state"] = state
            data["animation_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_state = data.get("animation_state", AnimationState.Idle)
    var state: StringName = data.get("animation_tree_state", [&"Idle", &"Attract"][animation_state])
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.start(state, true)
    var seek_node := "IdleTimeSeek" if state == &"Idle" else "TimeSeek"
    animation_tree.set("parameters/StateMachine/%s/%s/seek_request" % [state, seek_node], data.get("animation_position", 0.0))

func start_attract() -> void:
    animation_state = AnimationState.Attract

func finish_attract() -> void:
    animation_state = AnimationState.Idle

func _on_animation_attract() -> void:
    animation_attract.emit()

func _on_animation_attract_end() -> void:
    animation_attract_end.emit()

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
