class_name TwinSunflowerSunProduceComponent extends SunProduceComponent
## 支持双子向日葵进行阳光生产的组件

## 首次产光时间的范围
var create_time_range_first: Vector2 = Vector2(3, 12.5)

## 非首次产光时间的范围
var create_time_range_other: Vector2 = Vector2(23.5, 25)

## 生产阳光的速度倍率
var produce_speed: float = 1.0

var _sun_produce_timer: Timer

func _ready():
    if _sun_produce_timer:
        return
    _sun_produce_timer = Timer.new()
    _sun_produce_timer.name = "SunProduceTimer"
    _sun_produce_timer.one_shot = true
    _sun_produce_timer.timeout.connect(_on_sun_produce_timer_timeout)
    add_child(_sun_produce_timer)

    (get_parent() as TwinSunflower).animation_produce_sun.connect(_on_animation_produce_sun)

    if enabled and not (get_parent() as Entity).is_restoring:
        var produce_interval := randf_range(create_time_range_first.x / produce_speed, create_time_range_first.y / produce_speed)
        _sun_produce_timer.start(produce_interval)

func initialize(data: Dictionary) -> void:
    sun_value = data.get("sun_value", sun_value)
    create_time_range_first = data.get("first_produce_interval", create_time_range_first)
    create_time_range_other = data.get("produce_interval", create_time_range_other)
    produce_speed = data.get("produce_speed", produce_speed)

func save() -> Dictionary:
    return {
        "sun_value": sun_value,
        "create_time_range_first": create_time_range_first,
        "create_time_range_other": create_time_range_other,
        "produce_speed": produce_speed,
        "_sun_produce_timer_remaining": _sun_produce_timer.time_left,
    }

func restore(data: Dictionary):
    sun_value = data.get("sun_value", sun_value)
    create_time_range_first = data.get("create_time_range_first", create_time_range_first)
    create_time_range_other = data.get("create_time_range_other", create_time_range_other)
    produce_speed = data["produce_speed"]
    var remaining: float = data.get("_sun_produce_timer_remaining", 0.0)
    add_post_restore(func(_context: RestoreContext) -> void:
        if not enabled:
            return
        if remaining > 0.0:
            _sun_produce_timer.start(remaining)
        else:
            var produce_interval := randf_range(create_time_range_first.x / produce_speed, create_time_range_first.y / produce_speed)
            _sun_produce_timer.start(produce_interval)
    )

func _on_enabled() -> void:
    if _sun_produce_timer:
        _sun_produce_timer.start(_sun_produce_timer.wait_time)

func _on_disabled() -> void:
    if _sun_produce_timer:
        _sun_produce_timer.stop()

func _on_sun_produce_timer_timeout():
    _produce_sun()
    var produce_interval := randf_range(create_time_range_other.x / produce_speed, create_time_range_other.y / produce_speed)
    _sun_produce_timer.start(produce_interval)

func _spawn_sun():
    var board := (get_parent() as Entity).context as Board
    var twin_sunflower := get_parent() as TwinSunflower
    var markers: Array[Marker2D] = [
        twin_sunflower.sun_produce_marker_1,
        twin_sunflower.sun_produce_marker_2,
    ]
    for marker in markers:
        var new_sun := Global.entity_registry.create(&"sun", &"classic") as Sun
        new_sun.sun_value = self.sun_value
        board.add_entity(new_sun)
        var sun_movement_comp := Component.require_comp(new_sun, SunMovementComponent) as SunMovementComponent
        sun_movement_comp.create_from_plant(marker.global_position)

func _produce_sun():
    var twin_sunflower := get_parent() as TwinSunflower
    Global.audio_manager.play_sfx(&"spawn_sun")
    twin_sunflower.animation_tree.set("parameters/GlowTimeSeek/seek_request", 0.0)
    twin_sunflower.animation_tree.set("parameters/GlowOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _on_animation_produce_sun():
    _spawn_sun()
