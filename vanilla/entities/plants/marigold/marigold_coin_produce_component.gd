class_name MarigoldCoinProduceComponent extends Component
## 支持金盏花进行钱币生产的组件

## 首次产币时间的范围
var create_time_range_first: Vector2 = Vector2(3, 12.5)

## 非首次产币时间的范围
var create_time_range_other: Vector2 = Vector2(23.5, 25)

## 生产钱币的速度倍率
var produce_speed: float = 1.0

## 生成金币的概率，其余为银币
var gold_chance: float = 0.1

var _coin_produce_timer: Timer

func _ready():
    if _coin_produce_timer:
        return
    _coin_produce_timer = Timer.new()
    _coin_produce_timer.name = "CoinProduceTimer"
    _coin_produce_timer.one_shot = true
    _coin_produce_timer.timeout.connect(_on_coin_produce_timer_timeout)
    add_child(_coin_produce_timer)

    (get_parent() as Marigold).animation_produce_coin.connect(_on_animation_produce_coin)

    if enabled and not (get_parent() as Entity).is_restoring:
        var produce_interval := randf_range(create_time_range_first.x / produce_speed, create_time_range_first.y / produce_speed)
        _coin_produce_timer.start(produce_interval)

func initialize(data: Dictionary) -> void:
    gold_chance = data.get("gold_chance", gold_chance)
    create_time_range_first = data.get("first_produce_interval", create_time_range_first)
    create_time_range_other = data.get("produce_interval", create_time_range_other)
    produce_speed = data.get("produce_speed", produce_speed)

func save() -> Dictionary:
    return {
        "gold_chance": gold_chance,
        "create_time_range_first": create_time_range_first,
        "create_time_range_other": create_time_range_other,
        "produce_speed": produce_speed,
        "_coin_produce_timer_remaining": _coin_produce_timer.time_left,
    }

func restore(data: Dictionary):
    gold_chance = data.get("gold_chance", gold_chance)
    create_time_range_first = data.get("create_time_range_first", create_time_range_first)
    create_time_range_other = data.get("create_time_range_other", create_time_range_other)
    produce_speed = data["produce_speed"]
    var remaining: float = data.get("_coin_produce_timer_remaining", 0.0)
    add_post_restore(func(_context: RestoreContext) -> void:
        if not enabled:
            return
        if remaining > 0.0:
            _coin_produce_timer.start(remaining)
        else:
            var produce_interval := randf_range(create_time_range_first.x / produce_speed, create_time_range_first.y / produce_speed)
            _coin_produce_timer.start(produce_interval)
    )

func _on_enabled() -> void:
    if _coin_produce_timer:
        _coin_produce_timer.start(_coin_produce_timer.wait_time)

func _on_disabled() -> void:
    if _coin_produce_timer:
        _coin_produce_timer.stop()

func _on_coin_produce_timer_timeout():
    _produce_coin()
    var produce_interval := randf_range(create_time_range_other.x / produce_speed, create_time_range_other.y / produce_speed)
    _coin_produce_timer.start(produce_interval)

func _spawn_coin():
    var board := (get_parent() as Entity).context as Board
    var marigold := get_parent() as Marigold
    var coin_id := &"coin_gold" if randf() < gold_chance else &"coin_silver"
    var new_coin := Global.entity_registry.create(coin_id, &"classic") as CurrencyCollectible
    board.add_entity(new_coin)
    var coin_movement_comp := Component.require_comp(new_coin, CurrencyMovementComponent) as CurrencyMovementComponent
    coin_movement_comp.create_from_drop(marigold.coin_produce_marker.global_position)

func _produce_coin():
    var marigold := get_parent() as Marigold
    Global.audio_manager.play_sfx(&"spawn_sun")
    marigold.animation_tree.set("parameters/GlowOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _on_animation_produce_coin():
    _spawn_coin()
