class_name HypnoShroom extends Plant
## 魅惑菇

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_timescale = idle_time_scale
    _apply_sleep_animation()

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/Transition/transition_request",
        "parameters/WakeupOneShot/request")

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_animation()

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    if animation_tree and animation_tree.active:
        var node := &"Sleep" if is_sleeping else &"Idle"
        data["animation_position"] = animation_tree.get("parameters/%s/current_position" % node)
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_timescale = idle_time_scale
    var animation_position: float = data.get("animation_position", 0.0)
    _apply_sleep_animation()
    var seek := &"SleepTimeSeek" if is_sleeping else &"IdleTimeSeek"
    animation_tree.set("parameters/%s/seek_request" % seek, animation_position)

func _apply_sleep_animation() -> void:
    animation_tree.set("parameters/Transition/transition_request",
        "sleep" if is_sleeping else "idle")
