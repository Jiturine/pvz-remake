class_name SplitPeaAttackComponent extends AttackComponent
## 支持裂荚射手进行攻击的组件

## 攻击间隔范围(秒)
var attack_cd_range: Vector2 = Vector2(1.36, 1.5)

## 相对植物的索敌范围；前后嘴分别按各自方向查询。
var query_box := BoxRange3D.from_axis_ranges(
    0.0, 10.0,
    -0.4, 0.4,
    0.25, 0.75
)

## 发射的豌豆的飞行速度(格/秒)
var pea_speed: float = 4.1625 # 3.33 * 100 / 80

# 后嘴在主周期最后 0.25 秒检测第一发，周期结束时补第二发。
const REAR_SHOT_LEAD := 0.25

var _attack_cd_timer: Timer
var _first_rear_shot_fired := false

# 防止 start_attack 被重复调用
var _attack_started: bool = false

# 动画已请求但方法轨道尚未生成子弹。
var _pending_front_shot := false
var _pending_rear_shots := 0

# 用于 PhysicsServer3D intersect_shape 查询的 BoxShape3D（覆盖同排前方）
var _row_query_shape: BoxShape3D

func _ready() -> void:
    _attack_cd_timer = Timer.new()
    _attack_cd_timer.name = "splitPeaAttackTimer"
    _attack_cd_timer.one_shot = true
    _attack_cd_timer.timeout.connect(_on_cd_timer_timeout)
    add_child(_attack_cd_timer)

    var split_pea := get_parent() as SplitPea
    split_pea.front_animation_shoot.connect(_on_front_animation_shoot)
    split_pea.rear_animation_shoot.connect(_on_rear_animation_shoot)

    _row_query_shape = BoxShape3D.new()
    _row_query_shape.size = query_box.bounds.size

    if enabled and not (get_parent() as Entity).is_restoring:
        start_attack()

func _process(_delta: float) -> void:
    if not enabled or not _attack_started or _first_rear_shot_fired:
        return
    if _attack_cd_timer.is_stopped() or _attack_cd_timer.time_left > REAR_SHOT_LEAD:
        return
    if not _has_target(Vector3.LEFT):
        return
    _first_rear_shot_fired = true
    _request_rear_shot()

func _on_enabled() -> void:
    if _attack_cd_timer == null:
        return
    if not _attack_started:
        start_attack()
    elif _attack_cd_timer.is_stopped():
        _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
    if _attack_cd_timer != null:
        _attack_cd_timer.stop()

func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)
    pea_speed = data.get("pea_speed", pea_speed)

func save() -> Dictionary:
    var data := super.save()
    data["pea_speed"] = pea_speed
    data["attack_cd_range"] = attack_cd_range
    data["attack_started"] = _attack_started
    data["main_time_left"] = _attack_cd_timer.time_left
    data["main_running"] = not _attack_cd_timer.is_stopped()
    data["first_rear_shot_fired"] = _first_rear_shot_fired
    data["pending_front_shot"] = _pending_front_shot
    data["pending_rear_shots"] = _pending_rear_shots
    return data

func restore(data: Dictionary) -> void:
    attack_damage = data.get("attack_damage", attack_damage)
    pea_speed = data.get("pea_speed", pea_speed)
    attack_cd_range = data.get("attack_cd_range", attack_cd_range)
    _attack_started = data.get("attack_started", false)
    _first_rear_shot_fired = data["first_rear_shot_fired"]
    _pending_front_shot = data.get("pending_front_shot", false)
    _pending_rear_shots = data.get("pending_rear_shots", 0)
    add_post_restore(func(_context: RestoreContext) -> void:
        if not enabled or not _attack_started:
            return
        if data.get("main_running", false):
            _attack_cd_timer.start(maxf(data.get("main_time_left", 0.01), 0.01))
        else:
            _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))
    )

func start_attack() -> void:
    if _attack_started or not enabled:
        return
    _attack_started = true

    _attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

# CD 计时器触发 → 分别检测前后同排僵尸，有则开火
func _on_cd_timer_timeout() -> void:
    if not enabled or not _attack_started:
        return
    _try_front_shot()
    if _first_rear_shot_fired:
        _request_rear_shot()
    _first_rear_shot_fired = false
    _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _try_front_shot() -> void:
    if _has_target(Vector3.RIGHT):
        _pending_front_shot = true
        (get_parent() as SplitPea).play_front_shoot_animation()

func _request_rear_shot() -> void:
    _pending_rear_shots += 1
    # 和双发射手一样排队，避免重启 OneShot 吞掉尚未出膛的子弹。
    if _pending_rear_shots == 1:
        (get_parent() as SplitPea).play_rear_shoot_animation()

# 检测指定方向同排是否有僵尸
func _has_target(local_direction: Vector3) -> bool:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as SplitPea
    var plant_pos_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var direction := plant.transform_local_offset(local_direction)
    var query_center := query_box.to_world(plant_pos_comp.position_3d, direction.x < 0.0).get_center()
    for geo_comp in board.intersect(_row_query_shape, query_center):
        var target := geo_comp.get_parent() as Character
        if _is_valid_attack_candidate(target, plant.faction):
            return true
    return false

# 射击动画中子弹出膛瞬间
func _on_front_animation_shoot() -> void:
    if _pending_front_shot:
        _pending_front_shot = false
        _shoot((get_parent() as SplitPea).front_projectile_marker, Vector3.RIGHT)

func _on_rear_animation_shoot() -> void:
    if not enabled or _pending_rear_shots <= 0:
        return
    _pending_rear_shots -= 1
    _shoot((get_parent() as SplitPea).rear_projectile_marker, Vector3.LEFT)
    if _pending_rear_shots > 0:
        (get_parent() as SplitPea).call_deferred(&"play_rear_shoot_animation")

func _shoot(projectile_marker: Marker2D, local_direction: Vector3) -> void:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as SplitPea
    var projectile := Global.entity_registry.create(&"pea", &"classic") as Projectile
    projectile.damage = attack_damage
    projectile.faction = plant.faction

    # 子弹继承植物的 board（Frontyard），用于 3D -> 2D 转换
    var plant_pos_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var projectile_pos_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent

    # marker 相对于植物的 2D 偏移，除以常数转为 3D 单位
    var offset_2d := projectile_marker.global_position - plant.global_position
    projectile_pos_comp.position_3d = plant_pos_comp.position_3d \
        + board.coord_2d_to_3d_in_xoz(offset_2d)

    var movement_comp := Component.require_comp(projectile, FlyMovementComponent) as FlyMovementComponent
    movement_comp.direction = plant.transform_local_offset(local_direction)
    movement_comp.speed = pea_speed

    board.add_entity(projectile)
    projectile_pos_comp.calc_position_2d()

func _is_valid_attack_candidate(target: Character, faction: Character.Faction) -> bool:
    if not is_instance_valid(target) or target.is_queued_for_deletion():
        return false
    var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
    if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == faction:
        return false
    if target.has_tag(&"untargetable"):
        return false
    if target.has_tag(&"airborne"):
        return false
    if target.has_tag(&"off_ground"):
        return false
    var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
    var candidate_board := target.context as Board
    if candidate_position_comp != null and candidate_board != null \
            and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
        return false
    return true
