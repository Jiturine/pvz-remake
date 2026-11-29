class_name DoomShroomComponent extends Component
## 毁灭菇爆炸功能的组件

const BLAST_GIZMO_COLOR := Color(0.65, 0.0, 0.8)

## 种植或唤醒后的爆炸引信时间
var fuse_duration := 1.0

var fuse_time_left := 1.0

## 爆炸伤害
var damage := 1800

## 爆炸半径
var blast_radius := 250.0 / 80.0

var started := false

var exploded := false

var _gizmo_id := -1

func _process(delta: float) -> void:
    var doom_shroom := get_parent() as DoomShroom
    if not enabled or not doom_shroom.placed or exploded:
        return
    # 睡眠动画也处于 Idle 状态，不能据此判断毁灭菇已经苏醒。
    if doom_shroom.is_sleeping:
        return
    if not started:
        if doom_shroom.animation_state != DoomShroom.AnimationState.Idle:
            return
        started = true
        fuse_time_left = fuse_duration
        doom_shroom.animation_state = DoomShroom.AnimationState.Explode
        Global.audio_manager.play_sfx(&"reverse_explosion")
    fuse_time_left = maxf(fuse_time_left - delta, 0.0)
    if fuse_time_left <= 0.0:
        _explode()

func initialize(data: Dictionary) -> void:
    fuse_duration = data.get("fuse_duration", fuse_duration)
    damage = data.get("damage", damage)
    blast_radius = data.get("blast_radius", blast_radius)
    fuse_time_left = fuse_duration
    

func save() -> Dictionary:
    return {
        "fuse_duration": fuse_duration, 
        "fuse_time_left": fuse_time_left, 
        "damage": damage,
        "blast_radius": blast_radius, 
        "started": started
    }

func restore(data: Dictionary) -> void:
    fuse_duration = data.get("fuse_duration", fuse_duration)
    damage = data.get("damage", damage)
    blast_radius = data.get("blast_radius", blast_radius)
    fuse_time_left = data.get("fuse_time_left", fuse_time_left)
    started = data.get("started", started)

func enter_context(_context: Node) -> void:
    if _gizmo_id != -1:
        return
    _gizmo_id = Global.gizmo_manager.add_sphere(
        self, _center, func() -> float: return blast_radius,
        BLAST_GIZMO_COLOR, &"attack",
    )

func exit_context() -> void:
    if _gizmo_id != -1:
        Global.gizmo_manager.remove(_gizmo_id)
        _gizmo_id = -1

func _explode() -> void:
    var board := (get_parent() as Entity).context as Board
    exploded = true
    var doom_shroom := get_parent() as DoomShroom
    for target in _find_targets():
        (Component.require_comp(target, HealthComponent) as HealthComponent).take_damage(
            damage, {"source": doom_shroom, "damage_type": &"ash"})
    _spawn_effect(doom_shroom)
    board.camera.shake(Vector2(3.0, -4.0), 0.12)
    board.camera.flash_screen(0.5)
    var coord := board.coord_2d_to_grid(doom_shroom.global_position)
    _remove_plants_at(coord)
    _create_crater(coord)
    Global.audio_manager.play_sfx(&"doomshroom")

func _find_targets() -> Array[Entity]:
    var board := (get_parent() as Entity).context as Board
    var result: Array[Entity] = []
    var doom_shroom := get_parent() as DoomShroom
    var position_comp := Component.require_comp(doom_shroom, Position3DComponent) as Position3DComponent
    var shape := SphereShape3D.new()
    shape.radius = blast_radius
    for target in board.query_characters(shape, position_comp.position_3d):
        if target.faction == doom_shroom.faction:
            continue
        result.append(target)
    return result

func _spawn_effect(doom_shroom: DoomShroom) -> void:
    var board := (get_parent() as Entity).context as Board
    var effect := Global.entity_registry.create(&"doom") as DoomEffect
    board.add_effect(effect, doom_shroom.global_position)

func _remove_plants_at(coord: Vector2i) -> void:
    var board := (get_parent() as Entity).context as Board
    for plant in board.get_plants_at(coord):
        board.remove_plant_entity(plant)
        plant.queue_free()

func _create_crater(coord: Vector2i) -> void:
    var board := (get_parent() as Entity).context as Board
    var old_crater := board.get_crater_at(coord)
    if old_crater:
        old_crater.queue_free()
    var crater := Global.entity_registry.create(&"crater", &"classic") as Crater
    crater.configure(board.get_crater_surface(coord))
    var crater_pos3d_comp := Component.require_comp(crater, Position3DComponent) as Position3DComponent
    crater_pos3d_comp.position_3d = 	board.coord_grid_to_3d(coord.x, coord.y)
    board.add_entity(crater)

func _center() -> Vector3:
    return (Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).position_3d
