class_name GatlingPea extends Plant
## 机枪射手

var idle_time_scale := 0.0

## 生成子弹的标记点
@export var projectile_marker: Marker2D

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(15.0, 20.0) / 12.0
    _apply_idle_time_scale()

func save() -> Dictionary:
    var result := super.save()
    result["idle_time_scale"] = idle_time_scale
    if animation_tree and animation_tree.active:
        result["idle_position"] = animation_tree.get("parameters/Idle/current_position")
        result["shooting"] = animation_tree.get("parameters/ShootingOneShot/active")
        if result["shooting"]:
            result["shoot_position"] = animation_tree.get("parameters/Shooting/current_position")
    return result

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_tree.set("parameters/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))
    if data.get("shooting", false):
        animation_tree.set("parameters/ShootingTimeSeek/seek_request", data.get("shoot_position", 0.0))
        animation_tree.set("parameters/ShootingOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _on_animation_shoot():
    animation_shoot.emit()

## 从开头播放四连发射击动画。
func play_shoot_animation() -> void:
    animation_tree.set("parameters/ShootingTimeSeek/seek_request", 0.0)
    animation_tree.set("parameters/ShootingOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)
    animation_tree.set("parameters/HeadIdleTimeScale/scale", idle_time_scale)
