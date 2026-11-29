class_name SunShroomComponent extends Component

var growth_time: float = 120.0

var growth_time_left: float = 120.0

func _ready() -> void:
    (get_parent() as SunShroom).grow_animation_end.connect(_on_grow_animation_end)

func _process(delta: float) -> void:
    if not enabled:
        return
    var sun_shroom := get_parent() as SunShroom
    if sun_shroom.animation_state != SunShroom.AnimationState.SmallIdle:
        return
    growth_time_left = maxf(growth_time_left - delta, 0.0)
    if growth_time_left <= 0.0 and sun_shroom.animation_state == SunShroom.AnimationState.SmallIdle:
        Global.audio_manager.play_sfx(&"plantgrow")
        sun_shroom.animation_state = SunShroom.AnimationState.Grow

func initialize(data: Dictionary) -> void:
    growth_time = data.get("growth_time", growth_time)
    growth_time_left = growth_time

func save() -> Dictionary:
    return {
        "growth_time": growth_time,
        "growth_time_left": growth_time_left
    }

func restore(data: Dictionary) -> void:
    growth_time = data.get("growth_time", growth_time)
    growth_time_left = data.get("growth_time_left", growth_time_left)

func _on_grow_animation_end() -> void:
    var sun_shroom := get_parent() as SunShroom
    if sun_shroom.animation_state == SunShroom.AnimationState.Grow:
        sun_shroom.animation_state = SunShroom.AnimationState.BigIdle
