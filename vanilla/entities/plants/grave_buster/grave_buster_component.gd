class_name GraveBusterComponent extends Component

const PIXELS_PER_3D_UNIT := 80.0
const START_HEIGHT_PIXELS := 40.0
const SINK_DISTANCE_PIXELS := 30.0

## 啃食用时
var eating_duration := 4.0

var eating_time_left := 4.0

var eating_started := false

var surface_z := 0.0

var _surface_z_initialized := false
var _debris: GraveBusterDebris

func _ready() -> void:
    Global.audio_manager.bind_sfx(self, &"gravebusterchomp", func() -> bool:
        var entity := get_parent() as Character
        return entity.placed and not entity.is_restoring and entity.context is Board and enabled and eating_started and eating_time_left > 0.0 and GameplayQuery.is_alive(entity)
    , false)
    var grave_buster := get_parent() as GraveBuster
    var position_comp := Component.require_comp(grave_buster, Position3DComponent) as Position3DComponent
    if not _surface_z_initialized:
        surface_z = position_comp.position_3d.z
        _surface_z_initialized = true
    # 战场高度完全由 Position3D 表达，Body 不再承担玩法位移。
    grave_buster.body.position = Vector2.ZERO
    grave_buster.landing_finished.connect(_start_eating)

func enter_context(_context: Node) -> void:
    var grave_buster := get_parent() as GraveBuster
    if grave_buster.is_restoring:
        return
    if grave_buster.animation_state == GraveBuster.AnimationState.Eating and not eating_started:
        _start_eating()
    _sync_eating_progress()


func _process(delta: float) -> void:
    if not enabled or not eating_started:
        return
    eating_time_left = maxf(eating_time_left - delta, 0.0)
    _sync_eating_progress()
    if eating_time_left <= 0.0:
        _finish_eating()

func exit_context() -> void:
    if is_instance_valid(_debris):
        _debris.queue_free()
        _debris = null

func initialize(data: Dictionary) -> void:
    eating_duration = data.get("eating_duration", eating_duration)
    eating_time_left = eating_duration

func save() -> Dictionary:
    return {
        "eating_duration": eating_duration,
        "eating_time_left": eating_time_left,
        "eating_started": eating_started,
        "surface_z": surface_z,
        "debris_persistent_id": _debris.ensure_persistent_id() if is_instance_valid(_debris) else 0,
    }

func restore(data: Dictionary) -> void:
    eating_duration = data.get("eating_duration", eating_duration)
    eating_time_left = data.get("eating_time_left", eating_time_left)
    eating_started = data.get("eating_started", eating_started)
    surface_z = data.get("surface_z", surface_z)
    _surface_z_initialized = true
    var debris_persistent_id: int = data.get("debris_persistent_id", 0)
    add_post_restore(func(context: RestoreContext) -> void:
        _debris = context.find_entity(debris_persistent_id) as GraveBusterDebris
        _sync_eating_progress()
    )

func _start_eating() -> void:
    var board := (get_parent() as Entity).context as Board
    if eating_started:
        return
    eating_started = true
    eating_time_left = eating_duration
    var grave_buster := get_parent() as GraveBuster
    _debris = Global.entity_registry.create(&"grave_buster_debris") as GraveBusterDebris
    board.add_effect(_debris, grave_buster.global_position)
    _sync_eating_progress()

func _sync_eating_progress() -> void:
    var progress := 1.0 - eating_time_left / maxf(eating_duration, 0.001) if eating_started else 0.0
    var grave_buster := get_parent() as GraveBuster
    var position_comp := Component.require_comp(grave_buster, Position3DComponent) as Position3DComponent
    var height_pixels := START_HEIGHT_PIXELS - SINK_DISTANCE_PIXELS * clampf(progress, 0.0, 1.0)
    position_comp.position_3d.z = surface_z + height_pixels / PIXELS_PER_3D_UNIT
    position_comp.calc_position_2d()
    if is_instance_valid(_debris):
        _debris.z_index = grave_buster.z_index + 4
        _debris.set_eating_progress(progress)

func _finish_eating() -> void:
    var board := (get_parent() as Entity).context as Board
    eating_started = false
    if is_instance_valid(_debris):
        _debris.queue_free()
        _debris = null
    var grave_buster := get_parent() as GraveBuster
    var coord := board.coord_2d_to_grid(grave_buster.global_position)
    for child in board.others_node.get_children():
        if child is Tombstone and (child as Tombstone).grid_coord == coord:
            child.queue_free()
            break
    var die := Global.entity_registry.create(&"grave_buster_die") as GraveBusterDie
    die.z_index = grave_buster.z_index + 4
    board.add_effect(die, grave_buster.global_position)
    board.remove_plant_entity(grave_buster)
    grave_buster.queue_free()
