class_name Chomper extends Plant
## 大嘴花

enum AnimationState {
    Idle,
    Bite,
    Chew,
    Swallow
}

## 咬动画合嘴时触发
signal animation_bite

## 咬动画结束时触发
signal animation_bite_end

## 吞咽动画结束时触发
signal animation_swallow_end

@export var animation_state: AnimationState = AnimationState.Idle

var is_idle: bool:
    get: return animation_state == AnimationState.Idle

var is_biting: bool:
    get: return animation_state == AnimationState.Bite

var is_chewing: bool:
    get: return animation_state == AnimationState.Chew

var is_swallowing: bool:
    get: return animation_state == AnimationState.Swallow

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

func start_bite():
    animation_state = AnimationState.Bite

func start_swallow():
    animation_state = AnimationState.Swallow
    
func start_chew():
    animation_state = AnimationState.Chew
    
func start_idle():
    animation_state = AnimationState.Idle

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    data["animation_state"] = animation_state
    if animation_tree and animation_tree.active:
        data["idle_position"] = animation_tree.get("parameters/StateMachine/Idle/current_position")
        data["bite_position"] = animation_tree.get("parameters/StateMachine/Bite/current_position")
        data["chew_position"] = animation_tree.get("parameters/StateMachine/Chew/current_position")
        data["swallow_position"] = animation_tree.get("parameters/StateMachine/Swallow/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_state = data.get("animation_state", animation_state)
    var animation_positions := {}
    for state_name in [&"Idle", &"Bite", &"Chew", &"Swallow"]:
        var key := String(state_name).to_lower() + "_position"
        animation_positions[state_name] = data.get(key, 0.0)
    _apply_idle_time_scale()
    if not animation_tree:
        return
    var state_name := _animation_state_name()
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.stop()
    playback.start(state_name, true)
    animation_tree.set(
        "parameters/StateMachine/%s/TimeSeek/seek_request" % state_name,
        animation_positions.get(state_name, 0.0),
    )

func _animation_state_name() -> StringName:
    return [&"Idle", &"Bite", &"Chew", &"Swallow"][animation_state]

func _apply_idle_time_scale() -> void:
    if animation_tree:
        animation_tree.set("parameters/StateMachine/Idle/TimeScale/scale", idle_time_scale)

func _on_animation_bite():
    animation_bite.emit()
    
func _on_animation_bite_end():
    animation_bite_end.emit()

func _on_animation_swallow_end():
    animation_swallow_end.emit()
