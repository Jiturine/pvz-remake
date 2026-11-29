class_name GoldMagnetComponent extends Component
## 扫描并吸取场上的银币、金币和钻石。

## 每轮最多吸取的钱币数量
var max_targets: int = 5

## 钱币生成后至少等待的时间(秒)
var min_coin_age: float = 0.5

## 待机时扫描钱币的间隔(秒)
var scan_interval: float = 0.5

## 一轮吸取完成后的冷却间隔范围(秒)
var attract_cd_range := Vector2(2.0, 3.0)

# 扫描或吸取冷却的剩余时间，两者共用同一个倒计时。
var _scan_remaining := 0.5

# 动画结束后还需等待所有被吸取的钱币到达，才能开始冷却。
var _animation_finished := false

func _ready() -> void:
    var plant := get_parent() as GoldMagnet
    plant.animation_attract.connect(_on_animation_attract)
    plant.animation_attract_end.connect(_on_animation_attract_end)

func _process(delta: float) -> void:
    var plant := get_parent() as GoldMagnet
    if not enabled or not plant.placed:
        return
    if plant.animation_state == GoldMagnet.AnimationState.Attract:
        if _animation_finished and not _has_attracting_coins():
            plant.finish_attract()
            _scan_remaining = randf_range(attract_cd_range.x, attract_cd_range.y)
        return
    _scan_remaining -= delta
    if _scan_remaining > 0.0:
        return
    _scan_remaining = scan_interval
    if _find_target():
        _animation_finished = false
        plant.start_attract()

func initialize(data: Dictionary) -> void:
    super(data)
    max_targets = data.get("max_targets", max_targets)
    min_coin_age = data.get("min_coin_age", min_coin_age)
    scan_interval = data.get("scan_interval", scan_interval)
    attract_cd_range = data.get("attract_interval", attract_cd_range)
    _scan_remaining = scan_interval

func save() -> Dictionary:
    return {
        "max_targets": max_targets,
        "min_coin_age": min_coin_age,
        "scan_interval": scan_interval,
        "attract_cd_range": attract_cd_range,
        "scan_remaining": _scan_remaining,
        "animation_finished": _animation_finished,
    }

func restore(data: Dictionary) -> void:
    max_targets = data.get("max_targets", max_targets)
    min_coin_age = data.get("min_coin_age", min_coin_age)
    scan_interval = data.get("scan_interval", scan_interval)
    attract_cd_range = data.get("attract_cd_range", attract_cd_range)
    _scan_remaining = data.get("scan_remaining", scan_interval)
    _animation_finished = data.get("animation_finished", false)

# 动画方法轨道触发吸取，依次选择距离最近且尚未被吸取的钱币。
func _on_animation_attract() -> void:
    if not enabled or (get_parent() as GoldMagnet).animation_state != GoldMagnet.AnimationState.Attract:
        return
    Global.audio_manager.play_sfx(&"magnet_shroom")
    for _index in max_targets:
        var coin := _find_target()
        if coin == null:
            break
        var movement_comp := Component.require_comp(
            coin, CurrencyMovementComponent) as CurrencyMovementComponent
        movement_comp.attract_to(get_parent(), Vector2(
            randf_range(20.0, 40.0), randf_range(0.0, 20.0)))

func _on_animation_attract_end() -> void:
    _animation_finished = true

## 优先选择最近的钱币，排除刚生成、已收集或已被磁铁吸取的钱币。
func _find_target() -> CurrencyCollectible:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as GoldMagnet
    if Global.game.level == null or board == null:
        return null
    var closest: CurrencyCollectible
    var closest_distance := INF
    for entity in board.get_entities(&"collectible"):
        var coin := entity as CurrencyCollectible
        if coin == null:
            continue
        var movement_comp := Component.get_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent
        if coin.is_collected or movement_comp == null or movement_comp.age < min_coin_age \
                or is_instance_valid(movement_comp.magnet_target):
            continue
        var distance := plant.global_position.distance_squared_to(coin.global_position)
        if closest == null or distance < closest_distance:
            closest = coin
            closest_distance = distance
    return closest

## 是否仍有本株吸金磁吸取的钱币尚未到达。
func _has_attracting_coins() -> bool:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as GoldMagnet
    if Global.game.level == null or board == null:
        return false
    for entity in board.get_entities(&"collectible"):
        var movement_comp := Component.get_comp(entity, CurrencyMovementComponent) as CurrencyMovementComponent
        if movement_comp and movement_comp.magnet_target == plant:
            return true
    return false
