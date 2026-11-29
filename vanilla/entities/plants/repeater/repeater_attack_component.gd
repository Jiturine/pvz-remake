class_name RepeaterAttackComponent extends AttackComponent
## 双发射手独立攻击组件；维护相隔 25 tick 的两次动画请求。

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

## GizmoManager 返回的攻击范围 Gizmo 编号；-1 表示尚未注册。
var attack_gizmo_id: int = -1

var attack_cd_timer: Timer

# 防止 start_attack 被重复调用
var _attack_started: bool = false

# 用于 PhysicsServer3D intersect_shape 查询的 BoxShape3D（覆盖同排前方）
var _row_query_shape: BoxShape3D

## 两发子弹间隔时间
const FIRST_SHOT_REMAINING_TIME := 0.25

var _first_shot_fired := false

var _pending_animation_shots := 0

func _ready() -> void:
    attack_cd_timer = Timer.new()
    attack_cd_timer.name = "projectileAttackCdTimer"
    attack_cd_timer.one_shot = true
    attack_cd_timer.timeout.connect(_on_cd_timer_timeout)
    add_child(attack_cd_timer)
    get_parent().animation_shoot.connect(_on_animation_shoot)
    _row_query_shape = BoxShape3D.new()
    _row_query_shape.size = query_box.bounds.size
    if enabled and not (get_parent() as Entity).is_restoring:
        start_attack()

func _on_enabled() -> void:
    if attack_cd_timer == null:
        return
    if not _attack_started:
        start_attack()
    elif attack_cd_timer.is_stopped():
        attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
    if attack_cd_timer:
        attack_cd_timer.stop()

## 向 GizmoManager 注册实际用于索敌的长方体范围。
func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)
    shoot_direction = data.get("shoot_direction", shoot_direction)
    pea_speed = data.get("pea_speed", pea_speed)

func enter_context(_context: Node) -> void:
    if attack_gizmo_id != -1:
        return
    attack_gizmo_id = Global.gizmo_manager.add_box(
        get_parent(),
        _get_attack_gizmo_center,
        func(): return query_box.get_half_extents(),
        func(): return Color.RED,
        &"attack",
    )


func exit_context() -> void:
    if attack_gizmo_id == -1:
        return
    Global.gizmo_manager.remove(attack_gizmo_id)
    attack_gizmo_id = -1


func save() -> Dictionary:
    var data := super.save()
    data["_attack_started"] = _attack_started
    data["shoot_direction"] = shoot_direction
    data["pea_speed"] = pea_speed
    data["attack_cd_range"] = attack_cd_range
    data["attack_cd_remaining"] = attack_cd_timer.time_left
    data["attack_timer_running"] = not attack_cd_timer.is_stopped()
    data["first_shot_fired"] = _first_shot_fired
    data["pending_animation_shots"] = _pending_animation_shots
    return data

func restore(data: Dictionary):
    super.restore(data)
    _attack_started = data.get("_attack_started", false)
    shoot_direction = data["shoot_direction"]
    pea_speed = data["pea_speed"]
    attack_cd_range = data["attack_cd_range"]
    var timer_remaining: float = data.get("attack_cd_remaining", 0.0)
    var timer_running: bool = data.get("attack_timer_running", _attack_started)
    _first_shot_fired = data.get("first_shot_fired", false)
    _pending_animation_shots = data.get("pending_animation_shots", 0)
    add_post_restore(func(_context: RestoreContext) -> void:
        if not enabled or not _attack_started:
            return
        if timer_running and timer_remaining > 0.0:
            attack_cd_timer.start(timer_remaining)
        else:
            attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))
    )

func start_attack() -> void:
    if _attack_started or not enabled:
        return
    _attack_started = true
    
    attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

func update_speed(speed_product: float) -> void:
    if speed_product == 0.0:
        attack_cd_timer.paused = true
        return
    if not attack_cd_timer.is_stopped():
        if speed_product == 0.0:
            attack_cd_timer.paused = true
        else:
            attack_cd_timer.paused = false
            attack_cd_timer.start(attack_cd_timer.time_left / speed_product)
    attack_cd_timer.wait_time = randf_range(attack_cd_range.x, attack_cd_range.y) / speed_product

# CD 计时器触发 → 检测前方同排僵尸，有则开火
func _on_cd_timer_timeout() -> void:
    if not enabled or not _attack_started:
        return
    if _first_shot_fired:
        _request_shot_animation()
    _first_shot_fired = false
    attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

# 检测前方同排是否有僵尸
func _has_target_ahead() -> bool:
    var board := (get_parent() as Entity).context as Board
    var plant_pos_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent

    var query_center := query_box.to_world(
        plant_pos_comp.position_3d,
        (get_parent() as Character).get_mirror_sign() < 0.0,
    ).get_center()

    var geo_comps := board.intersect(_row_query_shape, query_center)
    for geo_comp in geo_comps:
        var target := geo_comp.get_parent() as Character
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
    if not enabled or _pending_animation_shots <= 0:
        return
    _pending_animation_shots -= 1
    _shoot()
    if _pending_animation_shots > 0:
        # 等当前方法轨道回调结束后再重启 OneShot，确保形成两段完整动画。
        (get_parent() as Repeater).play_shoot_animation.call_deferred()

func _shoot() -> void:
    var board := (get_parent() as Entity).context as Board
    Global.audio_manager.play_sfx(&"throw")
    var projectile_marker := (get_parent() as Repeater).projectile_marker
    var projectile := Global.entity_registry.create("pea", &"classic") as Projectile
    projectile.damage = attack_damage
    projectile.faction = (get_parent() as Character).faction

    # 子弹继承植物的 board（Frontyard），用于 3D -> 2D 转换
    var plant_pos_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
    var projectile_pos_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent
    
    # marker 相对于植物的 2D 偏移，除以常数转为 3D 单位
    var offset_2d := projectile_marker.global_position - (get_parent() as Node2D).global_position
    var offset_3d := board.coord_2d_to_3d_in_xoz(offset_2d)
    projectile_pos_comp.position_3d = plant_pos_comp.position_3d + offset_3d
    projectile_pos_comp.calc_position_2d()

    var movement_comp := Component.require_comp(projectile, FlyMovementComponent) as FlyMovementComponent
    var actual_shoot_direction := shoot_direction
    actual_shoot_direction = (get_parent() as Character).transform_local_offset(actual_shoot_direction)
    movement_comp.direction = actual_shoot_direction
    movement_comp.speed = pea_speed

    board.add_entity(projectile)

func _process(_delta: float) -> void:
    if not enabled or not _attack_started or _first_shot_fired:
        return
    if attack_cd_timer.is_stopped() or attack_cd_timer.time_left > FIRST_SHOT_REMAINING_TIME:
        return
    if not _has_target_ahead():
        return
    _first_shot_fired = true
    _request_shot_animation()


func _request_shot_animation() -> void:
    _pending_animation_shots += 1
    # 重启 OneShot，否则第一发的方法轨道事件会被第二次请求吞掉。
    if _pending_animation_shots == 1:
        (get_parent() as Repeater).play_shoot_animation()

# 返回考虑当前朝向后的攻击查询中心。
func _get_attack_gizmo_center() -> Vector3:
    var plant := get_parent() as Character
    var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    return query_box.to_world(position_comp.position_3d, plant.get_mirror_sign() < 0.0).get_center()
