class_name ThreepeaterAttackComponent extends AttackComponent
## 支持三线射手进行三行索敌、边缘补发及射击。

## 攻击间隔范围(秒)
var attack_cd_range: Vector2 = Vector2(1.36, 1.5)

## 射击方向
var shoot_direction: Vector3 = Vector3(1, 0, 0)

## 相对植物的三维索敌范围。
var query_box := BoxRange3D.from_axis_ranges(
    0.0, 100.0,
    -0.4, 0.4,
    0.0, 1.0
)

## 发射的豌豆的飞行速度(格/秒)
var pea_speed: float = 4.1625 # 3.33 * 100 / 80

var _attack_gizmo_ids: Array[int] = []

var _attack_cd_timer: Timer

# 防止 start_attack 被重复调用
var _attack_started: bool = false

# 动画已请求但方法轨道尚未生成子弹。
var _pending_animation_shot: bool = false

# 用于 PhysicsServer3D intersect_shape 查询的 BoxShape3D（覆盖同排前方）
var _row_query_shape: BoxShape3D

func _ready() -> void:
    if _attack_cd_timer:
        return
    _attack_cd_timer = Timer.new()
    _attack_cd_timer.name = "projectileAttackCdTimer"
    _attack_cd_timer.one_shot = true
    _attack_cd_timer.timeout.connect(_on_cd_timer_timeout)
    add_child(_attack_cd_timer)

    get_parent().animation_shoot.connect(_on_animation_shoot)

    _row_query_shape = BoxShape3D.new()
    _row_query_shape.size = query_box.bounds.size
    if enabled and not (get_parent() as Entity).is_restoring:
        start_attack()

func _on_enabled() -> void:
    if _attack_cd_timer == null:
        return
    if not _attack_started:
        start_attack()
    elif _attack_cd_timer.is_stopped():
        _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
    if _attack_cd_timer:
        _attack_cd_timer.stop()

func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)
    shoot_direction = data.get("shoot_direction", shoot_direction)
    pea_speed = data.get("pea_speed", pea_speed)

func enter_context(_context: Node) -> void:
    if not _attack_gizmo_ids.is_empty():
        return
    # 三个 Gizmo 分别对应下、中、上三行；边界行会钳制回本行，与实际索敌一致。
    for row_offset in [1, 0, -1]:
        _attack_gizmo_ids.append(Global.gizmo_manager.add_box(
            get_parent(),
            _get_attack_gizmo_center.bind(row_offset),
            func() -> Vector3: return query_box.get_half_extents(),
            Color.RED,
            &"attack",
        ))

func exit_context() -> void:
    for gizmo_id in _attack_gizmo_ids:
        Global.gizmo_manager.remove(gizmo_id)
    _attack_gizmo_ids.clear()

func save() -> Dictionary:
    var data := super.save()
    data["_attack_started"] = _attack_started
    data["shoot_direction"] = shoot_direction
    data["pea_speed"] = pea_speed
    data["attack_cd_range"] = attack_cd_range
    data["attack_cd_remaining"] = _attack_cd_timer.time_left
    data["attack_timer_running"] = not _attack_cd_timer.is_stopped()
    data["pending_animation_shot"] = _pending_animation_shot
    return data

func restore(data: Dictionary):
    super.restore(data)
    _attack_started = data.get("_attack_started", false)
    shoot_direction = data["shoot_direction"]
    pea_speed = data["pea_speed"]
    attack_cd_range = data["attack_cd_range"]
    var timer_remaining: float = data.get("attack_cd_remaining", 0.0)
    var timer_running: bool = data.get("attack_timer_running", _attack_started)
    _pending_animation_shot = data.get("pending_animation_shot", false)
    add_post_restore(func(_context: RestoreContext) -> void:
        if not enabled or not _attack_started:
            return
        if timer_running and timer_remaining > 0.0:
            _attack_cd_timer.start(timer_remaining)
        else:
            _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))
    )

func start_attack() -> void:
    if _attack_started or not enabled:
        return
    _attack_started = true

    _attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

func update_speed(speed_product: float) -> void:
    if speed_product == 0.0:
        _attack_cd_timer.paused = true
        return
    if not _attack_cd_timer.is_stopped():
        if speed_product == 0.0:
            _attack_cd_timer.paused = true
        else:
            _attack_cd_timer.paused = false
            _attack_cd_timer.start(_attack_cd_timer.time_left / speed_product)
    _attack_cd_timer.wait_time = randf_range(attack_cd_range.x, attack_cd_range.y) / speed_product

# CD 计时器触发 → 检测前方三行僵尸，有则开火
func _on_cd_timer_timeout() -> void:
    if not enabled or not _attack_started:
        return
    if _has_target_ahead():
        _pending_animation_shot = true
        (get_parent() as Threepeater).play_shoot_animation()
    _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

# 检测前方三行是否有可攻击目标。
func _has_target_ahead() -> bool:
    for row in _rows_to_fire():
        if _has_target_in_row(row):
            return true
    return false

func _has_target_in_row(row: int) -> bool:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as Character
    var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var row_y := board.coord_grid_to_3d(0, row).y
    var row_origin := Vector3(position_comp.position_3d.x, row_y, position_comp.position_3d.z)
    var query_center := query_box.to_world(row_origin, plant.get_mirror_sign() < 0.0).get_center()
    for geometry_comp in board.intersect(_row_query_shape, query_center):
        var target := geometry_comp.get_parent() as Character
        if target and _is_attackable_target(target):
            var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
            if target_position_comp.position_3d.x < board.get_projectile_right_boundary():
                return true
    return false

func _is_attackable_target(target: Character) -> bool:
    if not is_instance_valid(target) or target.is_queued_for_deletion():
        return false
    var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
    if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == (get_parent() as Character).faction:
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

# 射击动画中子弹出膛瞬间
func _on_animation_shoot() -> void:
    if not enabled or not _pending_animation_shot:
        return
    _pending_animation_shot = false
    _shoot()

func _shoot() -> void:
    Global.audio_manager.play_sfx(&"throw")
    var threepeater := get_parent() as Threepeater
    var rows := _rows_to_fire()
    _shoot_to_row(rows[0], threepeater.lower_projectile_marker)
    _shoot_to_row(rows[1], threepeater.center_projectile_marker)
    _shoot_to_row(rows[2], threepeater.upper_projectile_marker)

func _shoot_to_row(target_row: int, marker: Marker2D) -> void:
    var projectile := Global.entity_registry.create(&"pea", &"classic") as Projectile
    projectile.damage = attack_damage
    projectile.faction = (get_parent() as Character).faction
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as Character
    var plant_position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var own_row := _current_row()
    var projectile_position_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent
    var offset_2d := marker.global_position - (get_parent() as Node2D).global_position
    var marker_offset := board.coord_2d_to_3d_in_xoz(offset_2d)
    var own_row_y := board.coord_grid_to_3d(0, own_row).y
    var target_row_y := board.coord_grid_to_3d(0, target_row).y
    var projectile_z := plant_position_comp.position_3d.z + marker_offset.z

    projectile_position_comp.position_3d = Vector3(
        plant_position_comp.position_3d.x + marker_offset.x,
        own_row_y,
        projectile_z,
    )
    projectile_position_comp.calc_position_2d()
    var movement_comp := Component.require_comp(projectile, FlyMovementComponent) as FlyMovementComponent
    movement_comp.direction = plant.transform_local_offset(shoot_direction)
    movement_comp.speed = pea_speed
    if target_row != own_row:
        var lane_movement_comp := ThreepeaterLaneMovementComponent.new()
        lane_movement_comp.initialize({
            "start_y": own_row_y,
            "target_y": target_row_y,
        })
        projectile.add_child(lane_movement_comp)
    board.add_entity(projectile)

func _rows_to_fire() -> Array[int]:
    var board := (get_parent() as Entity).context as Board
    var own_row := _current_row()
    # 越界的那发补到自身行，始终生成三发。
    return [
        clampi(own_row + 1, 0, board.get_grid_rows() - 1),
        own_row,
        clampi(own_row - 1, 0, board.get_grid_rows() - 1),
    ]

func _current_row() -> int:
    var board := (get_parent() as Entity).context as Board
    var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
    return clampi(floori(position_comp.position_3d.y), 0, board.get_grid_rows() - 1)

# 返回考虑当前朝向后的指定行攻击查询中心。
func _get_attack_gizmo_center(row_offset: int) -> Vector3:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as Character
    var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var row := clampi(_current_row() + row_offset, 0, board.get_grid_rows() - 1)
    var row_y := board.coord_grid_to_3d(0, row).y
    var row_origin := Vector3(position_comp.position_3d.x, row_y, position_comp.position_3d.z)
    return query_box.to_world(row_origin, plant.get_mirror_sign() < 0.0).get_center()
