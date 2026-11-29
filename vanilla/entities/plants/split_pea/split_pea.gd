class_name SplitPea extends Plant
## 裂荚射手

## 向前的子弹生成点
@export var front_projectile_marker: Marker2D

## 向后的子弹生成点
@export var rear_projectile_marker: Marker2D

## 前面的头Shooting动画播放到生成子弹的位置时触发
signal front_animation_shoot

## 后面的头Shooting动画播放到生成子弹的位置时触发
signal rear_animation_shoot

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(15.0, 20.0) / 12.0
    _apply_idle_time_scale()
    

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    if animation_tree.active:
        for entry in [
            ["idle_position", "parameters/Idle/current_position"],
            ["front_idle_position", "parameters/HeadIdle/current_position"],
            ["rear_idle_position", "parameters/SplitPeaIdle/current_position"],
        ]:
            data[entry[0]] = animation_tree.get(entry[1])
        _save_oneshot(data, "front", "parameters/Shooting")
        _save_oneshot(data, "rear", "parameters/SplitPeaShooting")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_tree.set("parameters/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))
    animation_tree.set("parameters/HeadIdleTimeSeek/seek_request", data.get("front_idle_position", 0.0))
    animation_tree.set("parameters/SplitPeaIdleTimeSeek/seek_request", data.get("rear_idle_position", 0.0))
    _restore_oneshot(data, "front", "parameters/Shooting", Callable(self, "play_front_shoot_animation"))
    _restore_oneshot(data, "rear", "parameters/SplitPeaShooting", Callable(self, "play_rear_shoot_animation"))

func play_front_shoot_animation() -> void:
    animation_tree.set("parameters/ShootingOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func play_rear_shoot_animation() -> void:
    animation_tree.set("parameters/SplitPeaShootingOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _on_front_animation_shoot() -> void:
    front_animation_shoot.emit()

func _on_rear_animation_shoot() -> void:
    rear_animation_shoot.emit()

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)
    animation_tree.set("parameters/HeadIdleTimeScale/scale", idle_time_scale)
    animation_tree.set("parameters/SplitPeaIdleTimeScale/scale", idle_time_scale)

func _save_oneshot(data: Dictionary, key: String, path: String) -> void:
    var active: bool = animation_tree.get(path + "OneShot/active")
    data[key + "_shooting"] = active
    if active:
        data[key + "_shooting_position"] = animation_tree.get(path + "/current_position")

func _restore_oneshot(data: Dictionary, key: String, path: String, request: Callable) -> void:
    if not data.get(key + "_shooting", false):
        return
    animation_tree.set(path + "TimeSeek/seek_request", data.get(key + "_shooting_position", 0.0))
    request.call()
