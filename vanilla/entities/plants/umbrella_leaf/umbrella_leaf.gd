class_name UmbrellaLeaf extends Plant
## 叶子保护伞

enum AnimationState {
    Idle,
    Block
}

@export var animation_state: AnimationState = AnimationState.Idle

## 弹射动画结束时触发
signal animation_block_end

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_position"] = animation_tree.get(
        "parameters/StateMachine/Idle/current_position",
    )
    data["block_position"] = animation_tree.get(
        "parameters/StateMachine/Block/current_position",
    )
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", AnimationState.Idle)
    animation_tree.set(
        "parameters/StateMachine/Idle/IdleTimeSeek/seek_request",
        data.get("idle_position", 0.0),
    )
    if animation_state == AnimationState.Block:
        animation_tree.set(
            "parameters/StateMachine/Block/TimeSeek/seek_request",
            data.get("block_position", 0.0),
        )

## 播放一次保护动作；蹦极等空中威胁只依赖这项植物能力。
func play_block_animation() -> void:
    if animation_state == AnimationState.Block:
        return
    animation_state = AnimationState.Block

func _on_animation_block_end() -> void:
    animation_block_end.emit()
    animation_state = AnimationState.Idle
