class_name FumeShroomAttackComponent extends AttackComponent
## 支持大喷菇进行攻击的组件

# 保证烟雾位置曲线的远端不会越过固定的近端位置。
const MIN_ATTACK_WIDTH := 60.0 / 80.0

## 攻击距离
var attack_width := 340.0 / 80.0:
    set(value):
        attack_width = maxf(value, MIN_ATTACK_WIDTH)
        _sync_attack_range()

## 攻击间隔范围
var attack_cd_range := Vector2(1.36, 1.5)

## 相对植物的三维索敌范围
var query_box := BoxRange3D.from_axis_ranges(
    20.0 / 80.0, 360.0 / 80.0,
    -0.4, 0.4,
    0.0, 0.7
)

# 攻击检测范围的调试线框编号。
var attack_gizmo_id: int = -1

var attack_cd_timer: Timer

var _attack_started := false

var _pending_animation_shot := false

var _row_query_shape := BoxShape3D.new()

func _sync_attack_range() -> void:
    if query_box == null or _row_query_shape == null:
        return
    query_box = BoxRange3D.from_axis_ranges(
        20.0 / 80.0, 20.0 / 80.0 + attack_width,
        -0.4, 0.4, 0.0, 0.7,
    )
    _row_query_shape.size = query_box.bounds.size

func _ready() -> void:
    _row_query_shape.size = query_box.bounds.size
    attack_cd_timer = Timer.new()
    attack_cd_timer.name = "fumeAttackTimer"
    attack_cd_timer.one_shot = true
    attack_cd_timer.timeout.connect(_on_cd_timer_timeout)
    add_child(attack_cd_timer)
    var mushroom := get_parent() as FumeShroom
    mushroom.animation_shoot.connect(_on_animation_shoot)
    mushroom.animation_cloud.connect(_spawn_cloud)
    mushroom.sleeping_changed.connect(_on_sleeping_changed)
    _on_sleeping_changed(mushroom.is_sleeping)
    if enabled and not (get_parent() as Entity).is_restoring:
        _attack_started = true
        attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

func _on_enabled() -> void:
    if attack_cd_timer and attack_cd_timer.is_stopped():
        _attack_started = true
        attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
    if attack_cd_timer:
        attack_cd_timer.stop()

func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)
    attack_width = data.get("attack_width", attack_width)

func enter_context(_context: Node) -> void:
    if attack_gizmo_id != -1:
        return
    attack_gizmo_id = Global.gizmo_manager.add_box(
        get_parent(),
        _get_attack_gizmo_center,
        func() -> Vector3: return query_box.get_half_extents(),
        Color.RED,
        &"attack",
    )

func exit_context() -> void:
    if attack_gizmo_id == -1:
        return
    Global.gizmo_manager.remove(attack_gizmo_id)
    attack_gizmo_id = -1

func save() -> Dictionary:
    return {
        "attack_damage": attack_damage,
        "attack_cd_range": attack_cd_range, 
        "attack_started": _attack_started,
        "attack_width": attack_width,
        "time_left": attack_cd_timer.time_left, 
        "timer_running": not attack_cd_timer.is_stopped(),
        "pending_animation_shot": _pending_animation_shot
    }

func restore(data: Dictionary) -> void:
    attack_damage = data.get("attack_damage", attack_damage)
    attack_cd_range = data.get("attack_cd_range", attack_cd_range)
    attack_width = data.get("attack_width", attack_width)
    _attack_started = data.get("attack_started", false)
    _pending_animation_shot = data.get("pending_animation_shot", false)
    add_post_restore(func(_context: RestoreContext) -> void:
        if enabled and _attack_started and data.get("timer_running", false):
            attack_cd_timer.start(maxf(data.get("time_left", 0.01), 0.01))
    )

func _on_cd_timer_timeout() -> void:
    if enabled and _attack_started and _has_target_ahead():
        _pending_animation_shot = true
        (get_parent() as FumeShroom).play_shoot_animation()
    attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

# 查询攻击矩形内是否存在一个可受大喷菇攻击的目标。
func _has_target_ahead() -> bool:
    var board := (get_parent() as Entity).context as Board
    var fume := get_parent() as FumeShroom
    var position_comp := Component.require_comp(fume, Position3DComponent) as Position3DComponent
    var query_center := query_box.to_world(position_comp.position_3d, fume.get_mirror_sign() < 0.0).get_center()
    for geometry_comp in board.intersect(_row_query_shape, query_center):
        var target := geometry_comp.get_parent() as Character
        if _is_valid_attack_candidate(target, fume.faction):
            return true
    return false

func _on_animation_shoot() -> void:
    if not enabled or not _pending_animation_shot:
        return
    _pending_animation_shot = false
    _shoot()

func _shoot() -> void:
    Global.audio_manager.play_sfx(&"fume")
    var board := (get_parent() as Entity).context as Board
    var fume := get_parent() as FumeShroom
    var position_comp := Component.require_comp(fume, Position3DComponent) as Position3DComponent
    var query_center := query_box.to_world(position_comp.position_3d, fume.get_mirror_sign() < 0.0).get_center()
    var damaged: Dictionary[Character, bool] = {}
    for geometry_comp in board.intersect(_row_query_shape, query_center):
        var target := geometry_comp.get_parent() as Character
        if target and not damaged.has(target) and _is_valid_attack_candidate(target, fume.faction):
            damaged[target] = true
            Global.audio_manager.play_sfx(&"splat")
            (Component.require_comp(target, HealthComponent) as HealthComponent).take_damage(
                attack_damage,
                {"source": fume, "armor_mode": &"bypass_front_shield"},
            )

func _spawn_cloud() -> void:
    var board := (get_parent() as Entity).context as Board
    if not enabled or not _pending_animation_shot:
        return
    var fume := get_parent() as FumeShroom
    var cloud := Global.entity_registry.create("fume_cloud") as FumeCloud
    cloud.set_attack_distance_px(query_box.bounds.size.x * 80.0)
    cloud.z_index = fume.z_index + 1
    board.add_effect(cloud, fume.fume_cloud_marker.global_position)

func _get_attack_gizmo_center() -> Vector3:
    var fume := get_parent() as FumeShroom
    var position_comp := Component.require_comp(fume, Position3DComponent) as Position3DComponent
    return query_box.to_world(position_comp.position_3d, fume.get_mirror_sign() < 0.0).get_center()

func _on_sleeping_changed(is_sleeping: bool) -> void:
    set_blocked(&"mushroom_sleeping", is_sleeping)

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
            and candidate_position_comp.position_3d.x > candidate_board.get_grid_right_boundary():
        return false
    return true
