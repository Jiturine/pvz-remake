class_name TorchwoodComponent extends Component
## 火炬树桩转换豌豆子弹的能力组件

var ignition_box := BoxRange3D.from_center_half_extents(
    Vector3(0.0, 0.0, 49.0 / 80.0),
    Vector3(12.0 / 80.0, 0.4, 20.0 / 80.0),
)

var _query_shape := BoxShape3D.new()

var _gizmo_id := -1

# 子弹完整穿过火焰区后再转换
var _pending_projectiles: Dictionary[int, WeakRef] = {}

## 普通豌豆变为火焰豌豆后的伤害
var fire_pea_damage := 40

func _ready() -> void:
    _query_shape.size = ignition_box.bounds.size

func _physics_process(_delta: float) -> void:
    var board := (get_parent() as Entity).context as Board
    var torchwood := get_parent() as Torchwood
    if not enabled or not torchwood.placed:
        return
    var position_comp := Component.require_comp(torchwood, Position3DComponent) as Position3DComponent
    var overlapping_projectiles: Dictionary[int, Pea] = {}
    for geometry_comp in board.intersect(_query_shape, ignition_box.to_world(position_comp.position_3d).get_center()):
        var projectile := geometry_comp.get_parent() as Pea
        if not projectile or projectile.is_queued_for_deletion():
            continue
        overlapping_projectiles[projectile.get_instance_id()] = projectile

    # 已进入的子弹离开火焰区时完成转换。
    for instance_id in _pending_projectiles.keys():
        if overlapping_projectiles.has(instance_id):
            continue
        var projectile := _pending_projectiles[instance_id].get_ref() as Pea
        _pending_projectiles.erase(instance_id)
        if projectile == null or projectile.is_queued_for_deletion():
            continue
        if projectile.entity_id == &"pea":
            _replace_projectile(projectile, &"fire_pea", fire_pea_damage)
        elif projectile.entity_id == &"frozen_pea":
            _replace_projectile(projectile, &"pea", projectile.damage)

    # 新进入火焰区的子弹加入等待列表；其他火炬树桩各自维护自己的记录。
    for instance_id in overlapping_projectiles:
        if not _pending_projectiles.has(instance_id):
            _pending_projectiles[instance_id] = weakref(overlapping_projectiles[instance_id])

func initialize(data: Dictionary) -> void:
    fire_pea_damage = data.get("fire_pea_damage", fire_pea_damage)

func save() -> Dictionary:
    return {
        "fire_pea_damage": fire_pea_damage
    }
    
func restore(data: Dictionary) -> void:
    fire_pea_damage = data.get("fire_pea_damage", fire_pea_damage)

# 直接移动仍在运行的组件节点
func _replace_projectile(source: Pea, target_id: StringName, target_damage: int) -> void:
    Global.audio_manager.play_sfx(&"firepea" if target_id == &"fire_pea" else &"throw")
    var replacement := Global.entity_registry.create_without_components(target_id) as Pea
    replacement.damage = target_damage
    replacement.faction = source.faction
    replacement.set_tags(source.tags)
    replacement.transform = source.transform
    replacement.modulate = source.modulate
    replacement.z_index = source.z_index

    var board := source.context as Board
    var parent := source.get_parent()
    var source_index := source.get_index()
    source.set_physics_process(false)
    source.exit_context()
    for child in source.get_children():
        if child is Component:
            child.reparent(replacement)
    board.add_entity(replacement)
    parent.move_child(replacement, source_index)
    source.queue_free()

func enter_context(_context: Node) -> void:
    if _gizmo_id != -1:
        return
    _gizmo_id = Global.gizmo_manager.add_box(
        self,
        func() -> Vector3:
            var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
            return ignition_box.to_world(position_comp.position_3d).get_center(),
        func() -> Vector3: return ignition_box.get_half_extents(),
        Color(1.0, 0.45, 0.05),
        &"attack",
    )

func exit_context() -> void:
    if _gizmo_id != -1:
        Global.gizmo_manager.remove(_gizmo_id)
        _gizmo_id = -1
