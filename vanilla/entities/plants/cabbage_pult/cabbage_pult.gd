class_name CabbagePult extends Plant
## 卷心菜投手

enum AnimationState {
    Idle,
    Shooting
}

## 生成子弹的标记点
@export var projectile_marker: Marker2D

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

## Shooting动画结束时触发
signal shooting_finished

var animation_state := AnimationState.Idle

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()


func play_shoot_animation() -> void:
    animation_state = AnimationState.Shooting

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_time_scale"] = idle_time_scale
    data["idle_position"] = animation_tree.get("parameters/StateMachine/Idle/Idle/current_position")
    if animation_state == AnimationState.Shooting:
        data["shooting_position"] = animation_tree.get("parameters/StateMachine/Shooting/Shooting/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_state = data.get("animation_state", AnimationState.Idle)
    _apply_idle_time_scale()
    animation_tree.set(
        "parameters/StateMachine/Idle/IdleTimeSeek/seek_request",
        data.get("idle_position", 0.0)
    )
    if animation_state == AnimationState.Shooting:
        animation_tree.set(
            "parameters/StateMachine/Shooting/TimeSeek/seek_request",
            data.get("shooting_position", 0.0)
        )

func _on_animation_shoot() -> void:
    animation_shoot.emit()

func _on_shooting_finished() -> void:
    shooting_finished.emit()
    animation_state = AnimationState.Idle

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
