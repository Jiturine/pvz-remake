class_name KernelPult extends Plant
## 玉米投手

enum AnimationState { 
    Idle, 
    Shooting 
}

## 生成玉米粒子弹的标记点
@export var kernel_marker: Marker2D

## 生成黄油子弹的标记点
@export var butter_marker: Marker2D

@export var kernel_base_node: Node2D

@export var butter_base_node: Node2D

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

var animation_state := AnimationState.Idle

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()
    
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
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))
    if animation_state == AnimationState.Shooting:
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request", data.get("shooting_position", 0.0))

func play_shoot_animation() -> void:
    animation_state = AnimationState.Shooting

## 设置投掷子弹是玉米粒/黄油
func set_loaded_projectile(is_butter: bool) -> void:
    kernel_base_node.visible = not is_butter
    butter_base_node.visible = is_butter

func _on_animation_shoot() -> void:
    animation_shoot.emit()

func _on_shooting_finished() -> void:
    animation_state = AnimationState.Idle
    set_loaded_projectile(false)

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
