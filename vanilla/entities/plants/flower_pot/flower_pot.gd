class_name FlowerPot extends Plant
## 花盆

## 待机动画的随机速度倍率。
var idle_time_scale := 1.0

func _ready() -> void:
    if not is_restoring:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_timescale = idle_time_scale

## 保存花盆的视觉动画状态。
func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    return data

## 恢复花盆的视觉动画状态。
func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", 1.0)
    animation_timescale = idle_time_scale
