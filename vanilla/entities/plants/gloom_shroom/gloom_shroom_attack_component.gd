class_name GloomShroomAttackComponent extends AttackComponent
## 支持忧郁菇进行攻击的组件

## 攻击间隔范围(秒)
var attack_cd_range := Vector2(1.86, 2.0)

## 相对植物的三维索敌范围
var query_box := BoxRange3D.from_axis_ranges(
    -1.5, 1.5,
    -1.5, 1.5,
    0.0, 0.75
)

# 攻击检测范围的调试线框编号。
var attack_gizmo_id: int = -1

# 喷射期间继续累计冷却，动画结束后再判断是否开始下一轮攻击。
var _attack_cd_remaining := 0.0

var _query_shape := BoxShape3D.new()

func _ready() -> void:
    _query_shape.size = query_box.bounds.size
    var plant := get_parent() as GloomShroom
    plant.animation_shoot_cloud.connect(_on_animation_shoot_cloud)
    plant.animation_shoot_damage.connect(_on_animation_shoot_damage)
    plant.sleeping_changed.connect(_on_sleeping_changed)
    _on_sleeping_changed(plant.is_sleeping)
    if not (get_parent() as Entity).is_restoring:
        _attack_cd_remaining = randf_range(0.0, attack_cd_range.y)

func _process(delta: float) -> void:
    if not enabled or not (get_parent() as GloomShroom).placed:
        return
    _attack_cd_remaining -= delta
    var plant := get_parent() as GloomShroom
    if plant.animation_state == GloomShroom.AnimationState.Shooting:
        return
    if _attack_cd_remaining <= 0.0:
        _on_cd_timer_timeout()

func initialize(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_cd_range", attack_cd_range)

func enter_context(_context: Node) -> void:
    if attack_gizmo_id == -1:
        attack_gizmo_id = Global.gizmo_manager.add_box(self,
            func() -> Vector3:
                var p_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
                return query_box.to_world(p_comp.position_3d).get_center(),
            func() -> Vector3: return query_box.get_half_extents(),
            Color(0.55, 0.2, 0.8), &"attack")

func exit_context() -> void:
    if attack_gizmo_id != -1:
        Global.gizmo_manager.remove(attack_gizmo_id)
        attack_gizmo_id = -1

func save() -> Dictionary:
    var data := super()
    data["attack_cd_range"] = attack_cd_range
    data["cooldown"] = _attack_cd_remaining
    return data

func restore(data: Dictionary) -> void:
    super(data)
    attack_cd_range = data.get("attack_cd_range", attack_cd_range)
    _attack_cd_remaining = data.get("cooldown", 0.0)

func _on_cd_timer_timeout() -> void:
    _attack_cd_remaining = randf_range(attack_cd_range.x, attack_cd_range.y)
    if _has_target():
        (get_parent() as GloomShroom).play_shoot_animation()

func _has_target() -> bool:
    return not _targets().is_empty()

func _on_animation_shoot_cloud() -> void:
    if not enabled:
        return
    _spawn_cloud()

func _on_animation_shoot_damage() -> void:
    if enabled:
        _damage_targets()

func _damage_targets() -> void:
    var plant := get_parent() as GloomShroom
    for target in _targets():
        var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
        Global.audio_manager.play_sfx(&"splat")
        health_comp.take_damage(attack_damage, {
            "source": plant,
            "armor_mode": &"hit_front_shield_and_body"
        })

func _spawn_cloud() -> void:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as GloomShroom
    var cloud := Global.entity_registry.create(&"gloom_cloud", &"classic") as GloomCloud
    if cloud and plant.gloom_cloud_marker:
        cloud.z_index += plant.z_index
        board.add_effect(cloud, plant.gloom_cloud_marker.global_position)

func _targets() -> Array[Character]:
    var board := (get_parent() as Entity).context as Board
    var plant := get_parent() as GloomShroom
    var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var result: Array[Character] = []
    for geometry_comp in board.intersect(_query_shape, query_box.to_world(position_comp.position_3d).get_center()):
        var target := geometry_comp.get_parent() as Character
        if target != null and not result.has(target) and _is_valid_attack_candidate(target, plant.faction):
            result.append(target)
    return result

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
