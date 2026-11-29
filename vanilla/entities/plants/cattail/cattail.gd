class_name Cattail extends Plant
## 香蒲

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

## 生成子弹的标记点
@export var projectile_marker: Marker2D

enum AnimationState { 
    Idle, 
    Shooting 
}

var idle_time_scale := 0.0

var animation_state := AnimationState.Idle

## 由 Shooting 动画的方法轨道在尖刺离开花序时调用。
func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    data["animation_state"] = animation_state
    data["idle_position"] = animation_tree.get("parameters/StateMachine/Idle/Idle/current_position")
    if animation_state == AnimationState.Shooting:
        data["shooting_position"] = animation_tree.get(
            "parameters/StateMachine/Shooting/Shooting/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_state = data.get("animation_state", AnimationState.Idle)
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeSeek/seek_request",
        data.get("idle_position", 0.0))
    if animation_state == AnimationState.Shooting:
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request",
            data.get("shooting_position", 0.0))

func play_shoot_animation() -> void:
    animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request", 0.0)
    animation_state = AnimationState.Shooting

func _on_animation_shoot() -> void:
    animation_shoot.emit()
    
func _on_animation_shoot_end() -> void:
    if animation_state == AnimationState.Shooting:
        animation_state = AnimationState.Idle

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
