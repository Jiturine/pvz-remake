class_name LilyPad extends Plant
## 睡莲

var idle_time_scale := 1.0

func _ready() -> void:
    if not is_restoring:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_timescale = idle_time_scale

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", 1.0)
    animation_timescale = idle_time_scale
