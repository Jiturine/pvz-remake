class_name Threepeater extends Plant
## 三线射手类，管理该单位的动画。

## Shooting 动画播放到生成子弹的位置时触发。
signal animation_shoot

# Head2、Head1、Head3 分别对应下方、中间和上方的发射头。
@export var lower_projectile_marker: Marker2D

@export var center_projectile_marker: Marker2D

@export var upper_projectile_marker: Marker2D

## 待机动画的播放速率。
var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(15.0, 20.0) / 12.0
    _apply_idle_time_scale()

## 三个头同时播放射击动画，由中间头的方法轨道统一通知出膛。
func play_shoot_animation() -> void:
    for head in [&"Head1", &"Head2", &"Head3"]:
        animation_tree.set("parameters/%s/ShootingOneShot/request" % head,
            AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    if animation_tree and animation_tree.active:
        data["idle_position"] = animation_tree.get("parameters/Idle/current_position")
        var heads := {}
        for head in [&"Head1", &"Head2", &"Head3"]:
            var path := "parameters/%s/" % head
            var is_shooting: bool = animation_tree.get(path + "ShootingOneShot/active")
            # 动画请求尚未被 AnimationTree 消费时，也要保留这次射击。
            var shot_requested: bool = animation_tree.get(path + "ShootingOneShot/request") == AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
            var state := {
                "idle_position": animation_tree.get(path + "HeadIdle/current_position"),
                "is_shooting": is_shooting or shot_requested,
            }
            if is_shooting or shot_requested:
                state["shooting_position"] = animation_tree.get(path + "Shooting/current_position") if is_shooting else 0.0
            heads[head] = state
        data["heads"] = heads
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_tree.set("parameters/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))
    var heads: Dictionary = data.get("heads", {})
    for head in [&"Head1", &"Head2", &"Head3"]:
        var path := "parameters/%s/" % head
        var state: Dictionary = heads.get(head, {})
        animation_tree.set(path + "HeadIdleTimeSeek/seek_request", state.get("idle_position", 0.0))
        if state.get("is_shooting", false):
            animation_tree.set(path + "ShootingTimeSeek/seek_request", state["shooting_position"])
            animation_tree.set(path + "ShootingOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)
    for head in [&"Head1", &"Head2", &"Head3"]:
        animation_tree.set("parameters/%s/HeadIdleTimeScale/scale" % head, idle_time_scale)

func _on_animation_shoot() -> void:
    animation_shoot.emit()
