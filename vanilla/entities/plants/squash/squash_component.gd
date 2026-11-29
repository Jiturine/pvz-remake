class_name SquashComponent extends Component
## 窝瓜索敌并碾压僵尸的组件

## 阶段按原版 100Hz 玩法时钟计时；时间常量已从 tick 换算为秒。
enum Phase { READY, LOOK, PRE_LAUNCH, RISING, FALLING, LANDED }

## 观察目标持续 0.8 秒
const LOOK_TIME := 0.80

## 起跳前蓄力 0.45 秒
const PRE_LAUNCH_TIME := 0.45

## 上升阶段 0.5 秒，其中后 0.2 秒停在最高点。
const RISING_TIME := 0.50

## 前 0.3 秒完成横向移动和抬升，剩余时间保持位置。
const RISING_MOVE_TIME := 0.30

## 下落阶段 0.1 秒，到一半时结算伤害。
const FALLING_TIME := 0.10

## 陆地落地后保留 1 秒再删除；水中落地立即删除。
const LANDED_TIME := 1.00

## 按目标当前横向速度预判 0.3 秒后的落点。
const TARGET_LEAD_TIME := 0.30

## 最高点位于落点地面之上 1.5 格高。
const JUMP_HEIGHT := 120.0 / 80.0

## 普通目标在基础攻击矩形右侧额外搜索 70px。
const _NORMAL_TARGET_EXTRA_RANGE := 70.0 / 80.0

## 正在啃食的目标将额外搜索距离扩大到 110px。
const _EATING_TARGET_EXTRA_RANGE := 110.0 / 80.0

## 基础矩形左边界距根锚点 -20px，对应原版植物左上角 x + 20px。
const TARGET_LEFT := -20.0 / 80.0

## 基础矩形右边界距根锚点 +25px，对应原版植物左上角 x + 65px。
const _TARGET_BASE_RIGHT := 25.0 / 80.0

## 索敌盒在 Y 行深度轴上的总宽度为 0.8，中心两侧各 0.4。
const TARGET_HEIGHT := 0.8

## 索敌盒在 Z 高度轴上覆盖地面以上 0..1.0 个逻辑单位。
const TARGET_DEPTH := 1.0

## 碾压伤害
var damage := 1800

var phase := Phase.READY

var phase_time_left := 0.0

## 起跳时记录的 3D 起点；零向量仅为尚未起跳的初值。
var start_position := Vector3.ZERO

## 起跳时确定的 3D 落点；零向量仅为尚未选定落点的初值。
var target_position := Vector3.ZERO

## 窝瓜索敌目标
var target: Character

var damage_done := false

## 上一帧目标中心的 X 坐标；开始观察时写入实际坐标。
var _previous_target_x := 0.0

## 目标横向速度（逻辑单位/秒）；刚锁定时以 0 表示尚无两帧采样。
var _target_velocity_x := 0.0

var _query_shape := BoxShape3D.new()

## Gizmo 的 -1 表示尚未创建或已经移除；退出战场时重置为 -1。
var _target_gizmo_id := -1

var _eating_target_gizmo_id := -1

func enter_context(_context: Node) -> void:
    if _target_gizmo_id != -1:
        return
    _target_gizmo_id = Global.gizmo_manager.add_box(
        self,
        _target_gizmo_center.bind(_NORMAL_TARGET_EXTRA_RANGE),
        func() -> Vector3: return _target_gizmo_half_extents(_NORMAL_TARGET_EXTRA_RANGE),
        Color.RED,
        &"attack",
    )
    # 橙色外框仅允许已经在啃食的僵尸触发窝瓜；RGB (1, 0.55, 0.1) 只用于调试显示。
    _eating_target_gizmo_id = Global.gizmo_manager.add_box(
        self,
        _target_gizmo_center.bind(_EATING_TARGET_EXTRA_RANGE),
        func() -> Vector3: return _target_gizmo_half_extents(_EATING_TARGET_EXTRA_RANGE),
        Color(1.0, 0.55, 0.1),
        &"attack",
    )

func exit_context() -> void:
    if _target_gizmo_id != -1:
        Global.gizmo_manager.remove(_target_gizmo_id)
        _target_gizmo_id = -1
    if _eating_target_gizmo_id != -1:
        Global.gizmo_manager.remove(_eating_target_gizmo_id)
        _eating_target_gizmo_id = -1

func initialize(data: Dictionary) -> void:
    damage = data.get("damage", damage)

func save() -> Dictionary:
    return {
        "damage": damage,
        "phase": phase,
        "target_persistent_id": target.ensure_persistent_id() if is_instance_valid(target) else 0,
        "phase_time_left": phase_time_left,
        "start_position": start_position,
        "target_position": target_position,
        "damage_done": damage_done,
        "previous_target_x": _previous_target_x,
        "target_velocity_x": _target_velocity_x,
    }

func restore(data: Dictionary) -> void:
    initialize(data)
    phase = data.get("phase", Phase.READY)
    phase_time_left = data.get("phase_time_left", 0.0)
    start_position = data.get("start_position", Vector3.ZERO)
    target_position = data.get("target_position", Vector3.ZERO)
    damage_done = data.get("damage_done", false)
    _previous_target_x = data.get("previous_target_x", target_position.x)
    _target_velocity_x = data.get("target_velocity_x", 0.0)
    var target_id: int = data.get("target_persistent_id", 0)
    add_post_restore(func(context: RestoreContext) -> void:
        target = context.find_entity(target_id) as Character
        _sync_airborne_geometry()
    )

func _process(delta: float) -> void:
    var squash := get_parent() as Squash
    if not enabled or not squash.placed:
        return
    _update_target_velocity(delta)

    match phase:
        Phase.READY:
            target = _find_target(_NORMAL_TARGET_EXTRA_RANGE)
            if target:
                _begin_look(squash)
        Phase.LOOK, Phase.PRE_LAUNCH, Phase.RISING, Phase.FALLING, Phase.LANDED:
            _advance_phase(delta, squash)


func _begin_look(squash: Squash) -> void:
    Global.audio_manager.play_sfx(&"squash_hmm")
    phase = Phase.LOOK
    phase_time_left = LOOK_TIME
    var my_x := _position().position_3d.x
    var target_x := _target_center_3d(target).x
    _previous_target_x = target_x
    _target_velocity_x = 0.0
    squash.animation_state = Squash.AnimationState.LookLeft if target_x < my_x else Squash.AnimationState.LookRight


func _advance_phase(delta: float, squash: Squash) -> void:
    var board := (get_parent() as Entity).context as Board
    phase_time_left = maxf(phase_time_left - delta, 0.0)
    match phase:
        Phase.LOOK:
            if phase_time_left <= 0.0:
                phase = Phase.PRE_LAUNCH
                phase_time_left = PRE_LAUNCH_TIME
                squash.animation_state = Squash.AnimationState.JumpUp
        Phase.PRE_LAUNCH:
            if phase_time_left <= 0.0:
                _begin_rising()
        Phase.RISING:
            _update_rising()
            if phase_time_left <= 0.0:
                phase = Phase.FALLING
                phase_time_left = FALLING_TIME
                squash.animation_state = Squash.AnimationState.JumpDown
        Phase.FALLING:
            _update_falling()
            # 0.5 为下落阶段中点：0.1 秒下落开始后 0.05 秒命中，不等落地才伤害。
            if not damage_done and phase_time_left <= FALLING_TIME * 0.5:
                damage_done = true
                _do_damage()
            if phase_time_left <= 0.0:
                var position_comp := _position()
                position_comp.position_3d = target_position
                position_comp.calc_position_2d()
                if board.is_in_water(target_position):
                    _spawn_pool_landing()
                    squash.queue_free()
                    return
                board.camera.shake(Vector2(1.0, 4.0), 0.12)
                _spawn_landing_dust()
                phase = Phase.LANDED
                phase_time_left = LANDED_TIME
        Phase.LANDED:
            if phase_time_left <= 0.0:
                squash.queue_free()


func _begin_rising() -> void:
    var board := (get_parent() as Entity).context as Board
    var position_comp := _position()
    start_position = position_comp.position_3d
    if is_instance_valid(target):
        target_position = _target_center_3d(target)
        target_position.x += _target_velocity_x * TARGET_LEAD_TIME
    else:
        var replacement := _find_target(_NORMAL_TARGET_EXTRA_RANGE)
        if replacement:
            target_position = _target_center_3d(replacement)
        else:
            target_position = start_position
    target_position.y = start_position.y
    target_position.z = board.get_ground_z(target_position)
    phase = Phase.RISING
    phase_time_left = RISING_TIME
    damage_done = false
    _sync_airborne_geometry()


func _update_rising() -> void:
    var elapsed := RISING_TIME - phase_time_left
    var progress := clampf(elapsed / RISING_MOVE_TIME, 0.0, 1.0)
    progress = _original_ease_in_out(progress)
    var position_comp := _position()
    position_comp.position_3d.x = lerpf(start_position.x, target_position.x, progress)
    position_comp.position_3d.z = lerpf(start_position.z, target_position.z + JUMP_HEIGHT, progress)
    position_comp.calc_position_2d()


func _update_falling() -> void:
    # 1 - 剩余时间占比把进度从起始的 0 映射到落地的 1。
    var progress := _original_ease_in_out(1.0 - phase_time_left / FALLING_TIME)
    var position_comp := _position()
    position_comp.position_3d.x = target_position.x
    position_comp.position_3d.z = lerpf(target_position.z + JUMP_HEIGHT, target_position.z, progress)
    position_comp.calc_position_2d()

func _original_ease_in_out(value: float) -> float:
    var first := value * value * (3.0 - 2.0 * value)
    return first * first * (3.0 - 2.0 * first)

func _update_target_velocity(delta: float) -> void:
    if delta <= 0.0 or not is_instance_valid(target) or phase not in [Phase.LOOK, Phase.PRE_LAUNCH]:
        return
    var current_x := _target_center_3d(target).x
    _target_velocity_x = (current_x - _previous_target_x) / delta
    _previous_target_x = current_x


func _find_target(extra_range: float) -> Character:
    var board := (get_parent() as Entity).context as Board
    var position_comp := _position()
    var left := TARGET_LEFT
    var right := _TARGET_BASE_RIGHT + extra_range
    var query_box := BoxRange3D.from_axis_ranges(
        left, right, 
        -TARGET_HEIGHT * 0.5, 
        TARGET_HEIGHT * 0.5, 
        0.0, TARGET_DEPTH,
    )
    _query_shape.size = query_box.bounds.size
    var query_origin := position_comp.position_3d
    query_origin.z = board.get_ground_z(query_origin)
    query_origin = query_box.to_world(query_origin).get_center()

    var closest: Character
    # 正无穷表示尚未选到目标，使第一个有效候选能够成为最近目标。
    var closest_distance := INF
    for geometry_comp in board.intersect(_query_shape, query_origin):
        var candidate := geometry_comp.get_parent() as Character
        if not _can_target(candidate):
            continue
        var distance := absf(_target_center_3d(candidate).x - position_comp.position_3d.x)
        if distance < closest_distance:
            closest = candidate
            closest_distance = distance
    # 正在啃食的目标使用原版更宽的 110px 跨越距离。
    if not closest and extra_range < _EATING_TARGET_EXTRA_RANGE:
        var wider := _find_target(_EATING_TARGET_EXTRA_RANGE)
        if wider:
            var attack_comp := Component.get_comp(wider, ZombieBiteAttackComponent) as ZombieBiteAttackComponent
            if attack_comp != null and attack_comp.is_biting():
                return wider
    return closest

func _can_target(candidate: Character) -> bool:
    if not is_instance_valid(candidate) or candidate.is_queued_for_deletion():
        return false
    var candidate_health_comp := Component.get_comp(candidate, HealthComponent) as HealthComponent
    if candidate_health_comp == null or not candidate_health_comp.is_alive() or candidate.faction == (get_parent() as Character).faction:
        return false
    if candidate.has_tag(&"untargetable"):
        return false
    if candidate.has_tag(&"airborne"):
        return false
    if candidate.has_tag(&"off_ground"):
        return false
    var candidate_position_comp := Component.get_comp(candidate, Position3DComponent) as Position3DComponent
    var candidate_board := candidate.context as Board
    if candidate_position_comp != null and candidate_board != null \
            and candidate_position_comp.position_3d.x > candidate_board.get_grid_right_boundary():
        return false
    for tag in [&"headless", &"bungee"]:
        if candidate.has_tag(tag):
            return false
    return true

func _do_damage() -> void:
    var board := (get_parent() as Entity).context as Board
    var position_comp := _position()
    var damage_box := BoxRange3D.from_axis_ranges(
        -20.0 / 80.0, 25.0 / 80.0,
        -0.4, 0.4,
        0.0, 1.0,
    )
    _query_shape.size = damage_box.bounds.size
    var damaged: Array[Character] = []
    var origin := damage_box.to_world(position_comp.position_3d).get_center()
    for geometry_comp in board.intersect(_query_shape, origin):
        var candidate := geometry_comp.get_parent() as Character
        if not candidate or candidate.faction == (get_parent() as Character).faction or damaged.has(candidate):
            continue
        if not GameplayQuery.is_alive(candidate):
            continue
        var health_comp := Component.require_comp(candidate, HealthComponent) as HealthComponent
        damaged.append(candidate)
        health_comp.take_damage(damage, {
            "source": get_parent(),
            "armor_mode": &"hit_front_shield_and_body",
            "corpse_mode": &"remove",
        })

func _spawn_landing_dust() -> void:
    Global.audio_manager.play_sfx(&"gargantuar_thump")
    var board := (get_parent() as Entity).context as Board
    var dust := Global.entity_registry.create(&"squash_dust", &"classic") as SquashDust
    # 尘土位于窝瓜 render order + 4，避免被落地后的身体挡住。
    dust.z_as_relative = false
    dust.z_index = (get_parent() as Squash).z_index + 4
    board.add_effect(dust, board.coord_3d_to_2d(target_position))


func _spawn_pool_landing() -> void:
    var board := (get_parent() as Entity).context as Board
    var squash := get_parent() as Squash
    var point := target_position
    point.z = board.get_water_surface_z(point)
    var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
    splash.configure(Vector2.ONE, squash.z_index + 1)
    board.add_effect(splash, board.coord_3d_to_2d(point))
    Global.audio_manager.play_sfx(&"splat")
    Global.audio_manager.play_sfx(&"zombie_splash")

func _position() -> Position3DComponent:
    return Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent


func _target_position(entity: Character) -> Position3DComponent:
    return Component.require_comp(entity, Position3DComponent) as Position3DComponent


func _target_center_3d(entity: Character) -> Vector3:
    var geometry_comp := Component.get_comp(entity, GeometryComponent) as GeometryComponent
    return geometry_comp.get_center_3d() if geometry_comp else _target_position(entity).position_3d


# 阻塞几何体可让依赖战场物理查询的啃咬、碾压和选敌逻辑自然跳过它，但不改变生命组件。
func _sync_airborne_geometry() -> void:
    var geometry_comp := Component.get_comp(get_parent(), GeometryComponent) as GeometryComponent
    if geometry_comp:
        geometry_comp.set_blocked(
            &"squash_airborne",
            phase == Phase.RISING or phase == Phase.FALLING or phase == Phase.LANDED,
        )

func _target_gizmo_center(extra_range: float) -> Vector3:
    var board := (get_parent() as Entity).context as Board
    var position_comp := _position()
    var right := _TARGET_BASE_RIGHT + extra_range
    var center := position_comp.position_3d
    center.z = board.get_ground_z(center)
    return center + Vector3((TARGET_LEFT + right) * 0.5, 0.0, TARGET_DEPTH * 0.5)

func _target_gizmo_half_extents(extra_range: float) -> Vector3:
    var right := _TARGET_BASE_RIGHT + extra_range
    return Vector3(
        (right - TARGET_LEFT) * 0.5,
        TARGET_HEIGHT * 0.5,
        TARGET_DEPTH * 0.5,
    )

func _animation_state_for_phase() -> Squash.AnimationState:
    match phase:
        Phase.LOOK:
            return Squash.AnimationState.LookLeft if target_position.x < start_position.x else Squash.AnimationState.LookRight
        Phase.PRE_LAUNCH, Phase.RISING:
            return Squash.AnimationState.JumpUp
        Phase.FALLING, Phase.LANDED:
            return Squash.AnimationState.JumpDown
    return Squash.AnimationState.Idle
