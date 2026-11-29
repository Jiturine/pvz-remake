class_name Torchwood extends Plant
## 火炬树桩

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)
