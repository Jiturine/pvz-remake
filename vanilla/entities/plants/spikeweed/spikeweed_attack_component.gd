class_name SpikeweedAttackComponent extends AttackComponent
## 地刺检测敌人并进行攻击的组件

var attack_box := BoxRange3D.from_center_half_extents(
    Vector3(-5.0 / 80.0, 0.0, 0.15),
    Vector3(15.0 / 80.0, 0.15, 0.2),
)

const ATTACK_CYCLE_TIME := 1.0

const VEHICLE_DAMAGE := 1800

var attacking := false
var attack_elapsed := 0.0
var damage_done := false

var _query_shape := BoxShape3D.new()
var _gizmo_id := -1


func _ready() -> void:
    _query_shape.size = attack_box.bounds.size
    (get_parent() as Spikeweed).attack_animation_trigger.connect(_on_attack_animation_trigger)


func _process(delta: float) -> void:
    var spikeweed := get_parent() as Spikeweed
    if not enabled or not spikeweed.placed:
        return
    if not attacking:
        if not _query_targets().is_empty():
            _start_attack()
        return

    attack_elapsed += delta
    if attack_elapsed >= ATTACK_CYCLE_TIME:
        attacking = false
        attack_elapsed = 0.0
        damage_done = false

func save() -> Dictionary:
    var data := super.save()
    data["attacking"] = attacking
    data["attack_elapsed"] = attack_elapsed
    data["damage_done"] = damage_done
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    attacking = data.get("attacking", false)
    attack_elapsed = data.get("attack_elapsed", 0.0)
    damage_done = data.get("damage_done", false)

func enter_context(_context: Node) -> void:
    if _gizmo_id != -1:
        return
    _gizmo_id = Global.gizmo_manager.add_box(
        self,
        func() -> Vector3:
            var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
            return attack_box.to_world(position_comp.position_3d).get_center(),
        func() -> Vector3: return attack_box.get_half_extents(),
        Color(0.75, 0.2, 0.9),
        &"attack",
    )

func exit_context() -> void:
    if _gizmo_id != -1:
        Global.gizmo_manager.remove(_gizmo_id)
        _gizmo_id = -1

func _can_damage(target: Character, spikeweed: Spikeweed) -> bool:
    if not is_instance_valid(target) or target.is_queued_for_deletion():
        return false
    var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
    if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == spikeweed.faction:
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
    for tag in [&"underground", &"tangle_kelp_target"]:
        if target.has_tag(tag):
            return false
    return true
    
func _start_attack() -> void:
    attacking = true
    attack_elapsed = 0.0
    damage_done = false
    (get_parent() as Spikeweed).play_attack_animation()

# 动画方法轨道决定伤害帧，避免逻辑计时与动画变速后发生偏离。
func _on_attack_animation_trigger() -> void:
    if not enabled or not attacking or damage_done:
        return
    damage_done = true
    _damage_targets()

func _damage_targets() -> void:
    var board := (get_parent() as Entity).context as Board
    var spikeweed := get_parent() as Spikeweed
    var destroy_spikeweed := false
    for target in _query_targets():
        var damage := attack_damage
        if target.has_tag(&"spike_vulnerable_vehicle"):
            damage = VEHICLE_DAMAGE
            destroy_spikeweed = true
        var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
        Global.audio_manager.play_sfx(&"splat")
        health_comp.take_damage(damage, {
            "source": spikeweed,
            "damage_type": &"spike",
            "armor_mode": &"bypass_front_shield",
        })
    if destroy_spikeweed:
        board.remove_plant_entity(spikeweed)
        spikeweed.queue_free()

func _query_targets() -> Array[Character]:
    var board := (get_parent() as Entity).context as Board
    var spikeweed := get_parent() as Spikeweed
    var position_comp := Component.require_comp(spikeweed, Position3DComponent) as Position3DComponent
    var result: Array[Character] = []
    for geometry_comp in board.intersect(_query_shape, attack_box.to_world(position_comp.position_3d).get_center()):
        var target := geometry_comp.get_parent() as Character
        if not _can_damage(target, spikeweed) or result.has(target):
            continue
        result.append(target)
    return result
