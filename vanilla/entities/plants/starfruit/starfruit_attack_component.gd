class_name StarFruitAttackComponent extends AttackComponent
## 支持杨桃进行攻击的组件

## 攻击间隔范围(秒)
var attack_cd_range: Vector2 = Vector2(1.36, 1.5)

## 发射子弹的飞行速度(格/秒)
var projectile_speed: float = 4.1625 # 3.33 * 100 / 80

const LINE_HALF_WIDTH_PX := 35.0

const DIRECTIONS := [Vector2.LEFT, Vector2.DOWN, Vector2.UP, Vector2(0.8660254, 0.5), Vector2(0.8660254, -0.5)]

var _attack_cd_timer: Timer

# 动画已请求但方法轨道尚未生成子弹。
var _pending_animation_shot: bool = false

# 五向宽相位索敌共用形状，最终仍按屏幕弹道距离判断。
var _target_query_shape := BoxShape3D.new()

func _ready() -> void:
    _attack_cd_timer = Timer.new()
    _attack_cd_timer.name = "starFruitAttackTimer"
    _attack_cd_timer.one_shot = true
    _attack_cd_timer.timeout.connect(_on_cd_timer_timeout)
    add_child(_attack_cd_timer)

    (get_parent() as StarFruit).animation_shoot.connect(_on_animation_shoot)

    if enabled and not (get_parent() as Entity).is_restoring:
        _attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

func _on_enabled() -> void:
    if _attack_cd_timer and _attack_cd_timer.is_stopped():
        _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
    if _attack_cd_timer:
        _attack_cd_timer.stop()

func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)
    projectile_speed = data.get("projectile_speed", projectile_speed)

func save() -> Dictionary:
    var data := super.save()
    data["projectile_speed"] = projectile_speed
    data["attack_cd_range"] = attack_cd_range
    data["time_left"] = _attack_cd_timer.time_left
    data["running"] = not _attack_cd_timer.is_stopped()
    data["pending_shot"] = _pending_animation_shot
    return data

func restore(data: Dictionary) -> void:
    attack_damage = data.get("attack_damage", attack_damage)
    projectile_speed = data.get("projectile_speed", projectile_speed)
    attack_cd_range = data.get("attack_cd_range", attack_cd_range)
    _pending_animation_shot = data.get("pending_shot", false)
    add_post_restore(func(_context: RestoreContext) -> void:
        if enabled and data.get("running", false):
            _attack_cd_timer.start(maxf(data.get("time_left", 0.01), 0.01))
    )

# CD 计时器触发 → 检测五向弹道上的目标，有则开火
func _on_cd_timer_timeout() -> void:
    if enabled and _has_target():
        _pending_animation_shot = true
        (get_parent() as StarFruit).play_shoot_animation()
    _attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _has_target() -> bool:
    var plant := get_parent() as StarFruit
    var plant_pos_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var board := (get_parent() as Entity).context as Board
    var origin := plant_pos_comp.position_3d
    var px_x := board.coord_3d_to_2d(Vector3.RIGHT).x - board.coord_3d_to_2d(Vector3.ZERO).x
    var px_y := board.coord_3d_to_2d(Vector3(0.0, 1.0, 0.0)).y - board.coord_3d_to_2d(Vector3.ZERO).y
    var candidates: Dictionary[Zombie, bool] = {}
    for direction: Vector2 in DIRECTIONS:
        var ray := Vector2(direction.x / px_x, direction.y / px_y).normalized()
        # 使用保守厚度容纳投影比例差异；左向还覆盖原有的整行后方判断。
        var half_width := maxf(LINE_HALF_WIDTH_PX / absf(px_x), LINE_HALF_WIDTH_PX / absf(px_y))
        if direction == Vector2.LEFT:
            half_width = maxf(half_width, 1.0)
        _target_query_shape.size = Vector3(100.0, half_width * 2.0, 200.0)
        var query_center := origin + Vector3(ray.x, ray.y, 0.0) * 50.0
        var query_basis := Basis(Vector3(0.0, 0.0, 1.0), ray.angle())
        for geometry_comp in board.intersect(_target_query_shape, query_center, query_basis):
            var zombie := geometry_comp.get_parent() as Zombie
            if zombie != null:
                candidates[zombie] = true
    for target: Zombie in candidates:
        if not _is_valid_attack_candidate(target, plant.faction): continue
        var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
        # 同排后方可直接触发向左发射；脚底的屏幕坐标不能用于判定水平弹道。
        if floori(target_position_comp.position_3d.y) == floori(plant_pos_comp.position_3d.y) \
                and target_position_comp.position_3d.x < plant_pos_comp.position_3d.x:
            return true
        var geometry_comp := Component.get_comp(target, GeometryComponent) as GeometryComponent
        var target_center := geometry_comp.get_center_3d() if geometry_comp else target_position_comp.position_3d
        var relative := Vector2((target_center.x - origin.x) * px_x, (target_center.y - origin.y) * px_y)
        for direction: Vector2 in DIRECTIONS:
            if relative.dot(direction) > 0.0 and absf(relative.cross(direction)) <= LINE_HALF_WIDTH_PX:
                return true
    return false

# 射击动画中子弹出膛瞬间
func _on_animation_shoot() -> void:
    if not _pending_animation_shot:
        return
    _pending_animation_shot = false
    _shoot()

func _shoot() -> void:
    Global.audio_manager.play_sfx(&"throw")
    var plant := get_parent() as StarFruit
    var plant_pos_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var board := (get_parent() as Entity).context as Board
    var screen_zero := board.coord_3d_to_2d(Vector3.ZERO)
    var px_x := board.coord_3d_to_2d(Vector3.RIGHT).x - screen_zero.x
    var px_y := board.coord_3d_to_2d(Vector3(0.0, 1.0, 0.0)).y - screen_zero.y
    var px_z := screen_zero.y - board.coord_3d_to_2d(Vector3(0.0, 0.0, 1.0)).y
    assert(plant.left_marker != null, "Starfruit 需要左侧弹射物发射标记。")
    # 左侧发射点与植物锚点处于同一逻辑行；其屏幕高度决定五颗星共用的 z。
    var plant_screen_y := board.coord_3d_to_2d(plant_pos_comp.position_3d).y
    var height := plant_pos_comp.position_3d.z + (plant_screen_y - plant.left_marker.global_position.y) / px_z
    var markers: Array[Marker2D] = [plant.left_marker, plant.down_marker, plant.up_marker,
        plant.down_right_marker, plant.up_right_marker]
    var speed_px := projectile_speed * 80.0
    for index in DIRECTIONS.size():
        var direction: Vector2 = DIRECTIONS[index]
        var marker := markers[index]
        # 共用左侧发射点的高度，用行坐标承接各 marker 的屏幕纵向差异。
        var screen_point := marker.global_position
        var origin := Vector3(
            (screen_point.x - screen_zero.x) / px_x,
            (screen_point.y - screen_zero.y + height * px_z) / px_y,
            height,
        )
        var star := Global.entity_registry.create(&"star", &"classic") as Star
        star.damage = attack_damage
        star.faction = plant.faction
        (Component.require_comp(star, Position3DComponent) as Position3DComponent).position_3d = origin
        var movement_comp := Component.require_comp(star, FlyMovementComponent) as FlyMovementComponent
        movement_comp.direction = Vector3(direction.x * speed_px / px_x, direction.y * speed_px / px_y, 0.0)
        movement_comp.speed = 1.0
        board.add_entity(star)
        (Component.require_comp(star, Position3DComponent) as Position3DComponent).calc_position_2d()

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
