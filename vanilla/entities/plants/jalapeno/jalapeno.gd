class_name Jalapeno extends Plant
## 火爆辣椒

enum AnimationState {
    Idle,
    Explode
}

@export var animation_state: AnimationState = AnimationState.Idle

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    var state_name: String = AnimationState.keys()[animation_state]
    data["animation_position"] = animation_tree.get(
        "parameters/StateMachine/%s/%s/current_position" % [state_name, state_name],
    )
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", AnimationState.Idle)
    var state_name := StringName(AnimationState.keys()[animation_state])
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.start(state_name, true)
    animation_tree.set(
        "parameters/StateMachine/%s/%sTimeSeek/seek_request" % [state_name, state_name],
        data.get("animation_position", 0.0),
    )
