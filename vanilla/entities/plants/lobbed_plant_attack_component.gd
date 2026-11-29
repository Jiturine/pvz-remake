@abstract class_name LobbedPlantAttackComponent extends AttackComponent
## 投手共用的发射调度与三维目标落点计算组件

## 攻击间隔范围(秒)；各投手子类提供默认配置。
var attack_cd_range := Vector2.ZERO

## 落点相对出膛位置的最小水平距离(3D 格单位)。
var minimum_lob_distance := 0.0

## 普通弹种的实体注册 ID；特殊弹种由子类选择。
var projectile_id: StringName

# 单次发射调度计时器。
var _attack_cd_timer: Timer

# 仅允许已开始的射击动画产生一次子弹；读档保留此状态。
var shot_pending := false

# 同排前方宽相位查询；高度覆盖屋顶及特殊目标，具体资格仍由结果细筛。
var _target_query_shape := BoxShape3D.new()

func _ready() -> void:
    _attack_cd_timer = Timer.new()
    _attack_cd_timer.name = "lobbedAttackTimer"
    _attack_cd_timer.one_shot = true
    _attack_cd_timer.timeout.connect(_on_timeout)
    add_child(_attack_cd_timer)
    get_parent().connect(&"animation_shoot", _on_animation_shoot)
    if enabled and not (get_parent() as Entity).is_restoring:
        _attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

func _on_enabled() -> void:
    if _attack_cd_timer and _attack_cd_timer.is_stopped():
        _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
    if _attack_cd_timer:
        _attack_cd_timer.stop()
    shot_pending = false

## 子类先设置自身默认值，再调用本方法覆盖显式传入的配置；空字典保留子类默认值。
func initialize(data: Dictionary) -> void:
    super.initialize(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)
    minimum_lob_distance = data.get("minimum_lob_distance", minimum_lob_distance)
    projectile_id = data.get("projectile_id", projectile_id)

## 保存发射间隔及动画等待状态，不持久化临时目标引用。
func save() -> Dictionary:
    return {
        "attack_damage": attack_damage,
        "attack_interval": attack_cd_range,
        "minimum_lob_distance": minimum_lob_distance,
        "projectile_id": projectile_id,
        "time_left": _attack_cd_timer.time_left,
        "running": not _attack_cd_timer.is_stopped(),
        "shot_pending": shot_pending,
    }

## 恢复调度计时；动画事件触发时重新选择仍然有效的目标。
func restore(data: Dictionary) -> void:
    initialize(data)
    add_post_restore(func(_context: RestoreContext) -> void:
        # 目标引用不跨存档；若保存于 shooting 中，方法轨道触发时重新索敌。
        shot_pending = data.get("shot_pending", false)
        if enabled and data.get("running", false):
            _attack_cd_timer.start(maxf(data.get("time_left", 0.01), 0.01))
    )

func _on_timeout() -> void:
    if not enabled:
        return
    var target := _find_target()
    if target:
        _prepare_shot()
        shot_pending = true
        get_parent().call(&"play_shoot_animation")
    _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _find_target() -> Character:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as Character
    var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var best: Character
    var best_distance := INF
    _target_query_shape.size = Vector3(100.0, 1.0, 200.0)
    var query_center := position_comp.position_3d + Vector3(50.0, 0.0, 0.0)
    for hit_geometry in board.intersect(_target_query_shape, query_center):
        var target := hit_geometry.get_parent() as Zombie
        if not is_instance_valid(target) or target.is_queued_for_deletion():
            continue
        var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
        if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == plant.faction:
            continue
        if target.has_tag(&"untargetable"):
            continue
        if target.has_tag(&"airborne"):
            continue
        if target.has_tag(&"off_ground"):
            continue
        var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
        var candidate_board := target.context as Board
        if candidate_position_comp != null and candidate_board != null \
                and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
            continue
        var geometry_comp := Component.require_comp(target, GeometryComponent) as GeometryComponent
        if not geometry_comp.enabled:
            continue
        var offset := geometry_comp.get_center_3d() - position_comp.position_3d
        var depth := (geometry_comp as BoxGeometryComponent).half_extents.y if geometry_comp is BoxGeometryComponent else 0.0
        if offset.x <= 0.0 or absf(offset.y) > maxf(0.5, depth):
            continue
        if offset.x < best_distance or (offset.x == best_distance and best != null and target.get_index() < best.get_index()):
            best = target
            best_distance = offset.x
    return best

func _on_animation_shoot() -> void:
    if not enabled or not shot_pending:
        shot_pending = false
        return
    # 原版在真正抛出时重新 FindTargetZombie；动画期间目标死亡时不会朝旧对象发射。
    var target := _find_target()
    if target:
        _shoot(target)
    shot_pending = false

func _shoot(target: Character) -> void:
    Global.audio_manager.play_sfx(&"throw")
    var plant := get_parent() as Character
    var plant_position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var board := (get_parent() as Entity).context as Board
    var cabbage := Global.entity_registry.create(_projectile_entity_id(), &"classic") as LobbedProjectile
    cabbage.damage = _projectile_damage()
    cabbage.faction = plant.faction

    var cabbage_position_comp := Component.require_comp(cabbage, Position3DComponent) as Position3DComponent
    var marker_offset := _projectile_marker().global_position - plant.global_position
    cabbage_position_comp.position_3d = plant_position_comp.position_3d + board.coord_2d_to_3d_in_xoz(marker_offset)

    # 以碰撞体顶部中心为基准，按实际弹道时长预测水平位置，不再叠加固定偏移。
    var landing := _target_top_center(target)
    landing.x += _target_lead_x(target)
    # 保留最小抛射距离，使距离很近的目标仍有完整抛物线。
    landing.x = maxf(landing.x, cabbage_position_comp.position_3d.x + minimum_lob_distance)
    (Component.require_comp(cabbage, LobbedMovementComponent) as LobbedMovementComponent).launch(
        cabbage_position_comp.position_3d, landing
    )
    board.add_entity(cabbage)
    cabbage_position_comp.calc_position_2d()


func _target_top_center(target: Character) -> Vector3:
    var geometry_comp := Component.require_comp(target, GeometryComponent) as GeometryComponent
    var top := geometry_comp.get_center_3d()
    if geometry_comp is BoxGeometryComponent:
        top.z += (geometry_comp as BoxGeometryComponent).half_extents.z
    elif geometry_comp is SphereGeometryComponent:
        top.z += (geometry_comp as SphereGeometryComponent).radius
    return top

func _prepare_shot() -> void:
    pass

func _projectile_entity_id() -> StringName:
    return projectile_id

func _projectile_damage() -> int:
    return attack_damage

func _projectile_marker() -> Marker2D:
    return get_parent().get("projectile_marker") as Marker2D

func _target_lead_x(target: Character) -> float:
    var movement_comp := Component.get_comp(target, ZombieGroundMovementComponent) as ZombieGroundMovementComponent
    if movement_comp == null or not movement_comp.enabled:
        return 0.0
    return maxf(movement_comp.speed, 0.0) * target.get_effective_animation_timescale() \
        * float(target.direction) * LobbedMovementComponent.FLIGHT_TIME
