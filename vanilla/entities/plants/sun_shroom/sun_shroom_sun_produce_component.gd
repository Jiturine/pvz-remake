class_name SunShroomSunProduceComponent extends SunProduceComponent

## 首次产光时间的范围
var first_interval := Vector2(3.0, 12.5)

## 非首次产光时间的范围
var regular_interval := Vector2(23.5, 25.0)

var _sun_produce_timer: Timer

var _waiting_for_first_sun := true

func _ready() -> void:
    if _sun_produce_timer: return
    _sun_produce_timer = Timer.new()
    _sun_produce_timer.name = "SunProduceTimer"
    _sun_produce_timer.one_shot = true
    _sun_produce_timer.timeout.connect(_on_sun_produce_timer_timeout)
    add_child(_sun_produce_timer)
    (get_parent() as SunShroom).animation_produce_sun.connect(_spawn_sun)
    if enabled and not (get_parent() as Entity).is_restoring:
        _sun_produce_timer.start(_random_interval(first_interval))

func _process(_delta: float) -> void:
    if not _sun_produce_timer:
        return
    var state := (get_parent() as SunShroom).animation_state
    # 睡眠和 Grow 都保留当前倒计时；Grow 期间原版不更新生产逻辑。
    _sun_produce_timer.paused = not enabled or state not in [SunShroom.AnimationState.SmallIdle, SunShroom.AnimationState.BigIdle]

func save() -> Dictionary:
    return {
        "sun_value": sun_value, 
        "time_left": _sun_produce_timer.time_left,
        "waiting_for_first_sun": _waiting_for_first_sun
    }

func restore(data: Dictionary) -> void:
    sun_value = data.get("sun_value", sun_value)
    _waiting_for_first_sun = data.get("waiting_for_first_sun", _waiting_for_first_sun)
    var time_left: float = data.get("time_left", 0.0)
    add_post_restore(func(_context: RestoreContext) -> void:
        if enabled:
            _sun_produce_timer.start(time_left if time_left > 0.0 else _random_interval(
                first_interval if _waiting_for_first_sun else regular_interval))
    )

func _on_sun_produce_timer_timeout() -> void:
    var sun_shroom := get_parent() as SunShroom
    if sun_shroom.animation_state == SunShroom.AnimationState.SmallIdle:
        sun_value = 15
        sun_shroom.play_glow(false)
    elif sun_shroom.animation_state == SunShroom.AnimationState.BigIdle:
        sun_value = 25
        sun_shroom.play_glow(true)
    else:
        return
    _waiting_for_first_sun = false
    _sun_produce_timer.start(_random_interval(regular_interval))

func _spawn_sun() -> void:
    Global.audio_manager.play_sfx(&"spawn_sun")
    var board := (get_parent() as Entity).context as Board
    var sun_shroom := get_parent() as SunShroom
    var sun := Global.entity_registry.create(&"sun", &"classic") as Sun
    sun.sun_value = sun_value
    board.add_entity(sun)
    (Component.require_comp(sun, SunMovementComponent) as SunMovementComponent).create_from_plant(
        sun_shroom.sun_produce_marker.global_position)


func _random_interval(value_range: Vector2) -> float:
    return randf_range(value_range.x, value_range.y)

func _on_enabled() -> void:
    if _sun_produce_timer:
        _sun_produce_timer.paused = false
        if _sun_produce_timer.is_stopped():
            _sun_produce_timer.start(_random_interval(first_interval if _waiting_for_first_sun else regular_interval))

func _on_disabled() -> void:
    if _sun_produce_timer:
        _sun_produce_timer.paused = true
