class_name CattailAttackComponent extends AttackComponent
## 香蒲跨全场选取最近目标，并在每周期发射两次追踪尖刺。

## 攻击间隔范围(秒)
var attack_cd_range: Vector2 = Vector2(1.36, 1.5)

var _attack_cd_remaining := 0.0

# 第二根尖刺的剩余等待时间；负值表示当前没有安排第二发。
var _second_shot_timer := -1.0

# 动画已请求但方法轨道尚未生成子弹。
var _pending_animation_shot := false

func _ready() -> void:
    (get_parent() as Cattail).animation_shoot.connect(_on_animation_shoot)
    if not (get_parent() as Entity).is_restoring:
        _attack_cd_remaining = randf_range(0.0, attack_cd_range.y)

func _process(delta: float) -> void:
    if not enabled or not (get_parent() as Cattail).placed:
        return
    _attack_cd_remaining -= delta
    if _second_shot_timer >= 0.0:
        _second_shot_timer -= delta
        if _second_shot_timer <= 0.0:
            _second_shot_timer = -1.0
            _request_shot()
    if _attack_cd_remaining <= 0.0:
        _on_cd_timer_timeout()

func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_interval", attack_cd_range)

func save() -> Dictionary:
    var data := super.save()
    data["attack_cd_range"] = attack_cd_range
    data["attack_cd_remaining"] = _attack_cd_remaining
    data["second_shot_remaining"] = _second_shot_timer
    data["pending_animation_shot"] = _pending_animation_shot
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    attack_cd_range = data.get("attack_cd_range", attack_cd_range)
    _attack_cd_remaining = data.get("attack_cd_remaining", 0.0)
    _second_shot_timer = data.get("second_shot_remaining", -1.0)
    _pending_animation_shot = data.get("pending_animation_shot", false)

# 每轮攻击开始时索敌，并安排这一轮的第二根尖刺。
func _on_cd_timer_timeout() -> void:
    var interval := randf_range(attack_cd_range.x, attack_cd_range.y)
    _attack_cd_remaining = interval
    if _find_target():
        _request_shot()
        # 原版在下一轮计数器剩余 50 tick 时发射第二根尖刺。
        _second_shot_timer = interval - 0.5

func _request_shot() -> void:
    if _find_target() == null:
        return
    _pending_animation_shot = true
    (get_parent() as Cattail).play_shoot_animation()

func _find_target() -> Character:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as Cattail
    var best: Character
    var best_score := -INF
    for entity in board.get_entities(&"zombie"):
        var target := entity as Character
        if not is_instance_valid(target) or target.is_queued_for_deletion():
            continue
        var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
        if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == plant.faction:
            continue
        if target.has_tag(&"untargetable"):
            continue
        var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
        var candidate_board := target.context as Board
        if candidate_position_comp != null and candidate_board != null \
                and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
            continue
        var geometry_comp := Component.get_comp(target, GeometryComponent) as GeometryComponent
        if geometry_comp == null:
            continue
        var target_center_2d := board.coord_3d_to_2d(geometry_comp.get_center_3d())
        var score := -plant.global_position.distance_to(target_center_2d)
        if target.has_tag(&"flying"):
            score += 10000.0
        if best == null or score > best_score:
            best = target
            best_score = score
    return best

# 射击动画中子弹出膛瞬间，重新选择当前最合适的目标。
func _on_animation_shoot() -> void:
    if not enabled or not _pending_animation_shot:
        return
    _pending_animation_shot = false
    _shoot()

func _shoot() -> void:
    var board := (get_parent() as Entity).context as Board
    var target := _find_target()
    if target == null:
        return
    var plant := get_parent() as Cattail
    var plant_position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var projectile := Global.entity_registry.create(&"cattail_spike", &"classic") as CattailSpike
    projectile.damage = attack_damage
    projectile.faction = plant.faction
    var projectile_position_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent
    projectile_position_comp.position_3d = plant_position_comp.position_3d + board.coord_2d_to_3d_in_xoz(
        plant.projectile_marker.global_position - plant.global_position)
    (Component.require_comp(projectile, CattailHomingMovementComponent) as CattailHomingMovementComponent).launch(target)
    board.add_entity(projectile)
    Global.audio_manager.play_sfx(&"throw")
