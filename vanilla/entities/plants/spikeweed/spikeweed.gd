class_name Spikeweed extends Plant
## 地刺

## 当戳刺动画应当造成伤害时触发
signal attack_animation_trigger

## 戳刺动画结束时触发
signal attack_animation_end

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

## 每次戳刺动画结束后，按原版 12～15 FPS 重新随机待机速度。
func randomize_idle_time_scale() -> void:
    idle_time_scale = randf_range(12.0, 15.0) / 12.0
    _apply_idle_time_scale()

## 播放一次戳刺动画
func play_attack_animation() -> void:
    animation_tree.set("parameters/AttackTimeSeek/seek_request", 0.0)
    animation_tree.set("parameters/AttackOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    if animation_tree and animation_tree.active:
        data["idle_position"] = animation_tree.get("parameters/Idle/current_position")
        var is_attacking: bool = animation_tree.get("parameters/AttackOneShot/active")
        var attack_requested: bool = animation_tree.get("parameters/AttackOneShot/request") == AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
        data["is_attacking"] = is_attacking or attack_requested
        if is_attacking or attack_requested:
            data["attack_position"] = animation_tree.get("parameters/Attack/current_position") if is_attacking else 0.0
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_tree.set("parameters/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))
    if data.get("is_attacking", false):
        animation_tree.set("parameters/AttackOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
        animation_tree.set("parameters/AttackTimeSeek/seek_request", data["attack_position"])

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)

func _on_attack_animation_trigger():
    attack_animation_trigger.emit()
    
func _on_attack_animation_end():
    randomize_idle_time_scale()
    attack_animation_end.emit()
