class_name TangleKelpComponent extends Component

enum Phase { READY, GRABBING, DRAGGING }

## 从开始抓取累计 0.5 秒后，进入拖拽阶段并在目标处再次生成水花。
const DRAG_TIME := 0.5
## 从开始抓取累计 0.8 秒后，在水草自身位置生成收尾水花，仅触发一次。
const SPLASH_TIME := 0.8
## 从开始抓取累计 1.0 秒后，消灭目标、清除抓取效果并移除水草。
const FINISH_TIME := 1.0
## 拖拽期间每秒降低的三维高度：100 像素 / 80 像素每高度单位。
const SINK_SPEED := 100.0 / 80.0

var phase := Phase.READY
## 从开始抓取累计的时间（秒），进入拖拽阶段时不重置；随存档恢复。
var elapsed := 0.0
var target: Character

var splash_spawned := false

var grab_visual: TangleKelpGrab

var _query_shape := BoxShape3D.new()

var query_box := BoxRange3D.from_axis_ranges(
    -0.5, 0.5,
    -0.15, 0.15,
    0.0, 1.0
)

func _ready() -> void:
    _query_shape.size = query_box.bounds.size

func _process(delta: float) -> void:
    var kelp := get_parent() as Plant
    if not enabled or not kelp.placed:
        return
    if phase == Phase.READY:
        target = _find_target()
        if target:
            _begin_grab()
        return

    elapsed += delta
    if not is_instance_valid(target):
        _finish()
        return
    if elapsed >= DRAG_TIME and phase != Phase.DRAGGING:
        phase = Phase.DRAGGING
        _spawn_target_splash()
    if phase == Phase.DRAGGING:
        # 下沉时所有部件都参与水面裁剪，不再保留游泳时的泳圈和手部豁免。
        for root in target.body.clip_excluded_roots.duplicate():
            target.body.set_clip_excluded(root, false)
        _target_position().position_3d.z -= SINK_SPEED * delta
    if elapsed >= SPLASH_TIME and not splash_spawned:
        splash_spawned = true
        _spawn_finish_splashes()
    if elapsed >= FINISH_TIME:
        _finish()
        
func save() -> Dictionary:
    return {
        "phase": phase,
        "elapsed": elapsed,
        "target_persistent_id": target.ensure_persistent_id() if is_instance_valid(target) else 0,
        "splash_spawned": splash_spawned,
        "grab_visual": grab_visual.save() if is_instance_valid(grab_visual) else {},
    }


func restore(data: Dictionary) -> void:
    phase = data.get("phase", Phase.READY)
    elapsed = data.get("elapsed", 0.0)
    var target_persistent_id: int = data.get("target_persistent_id", 0)
    splash_spawned = data.get("splash_spawned", false)
    var grab_data: Dictionary = data.get("grab_visual", {})
    add_post_restore(func(context: RestoreContext) -> void:
        if phase == Phase.READY:
            return
        target = context.find_entity(target_persistent_id) as Character
        if target:
            target.add_tag(&"tangle_kelp_target")
            _set_target_blocked(true)
            _create_grab_visual(grab_data)
            grab_visual.run_post_restore(context)
    )

func _begin_grab() -> void:
    Global.audio_manager.play_sfx(&"floop")
    phase = Phase.GRABBING
    elapsed = 0.0
    target.add_tag(&"tangle_kelp_target")
    _set_target_blocked(true)
    if target is NormalZombieBase:
        (target as NormalZombieBase).start_walk()
    _spawn_target_splash()
    _create_grab_visual()

func _create_grab_visual(data: Dictionary = {}) -> void:
    grab_visual = Global.entity_registry.create(&"tangle_kelp_grab", &"classic") as TangleKelpGrab
    if not data.is_empty():
        grab_visual.restore(data)
    target.add_child(grab_visual)

func _set_target_blocked(blocked: bool) -> void:
    for child in target.get_children():
        if child is MovementComponent or child is AttackComponent:
            (child as Component).set_blocked(&"tangle_kelp", blocked)

func _find_target() -> Character:
    var kelp := get_parent() as Plant
    var board := (get_parent() as Entity).context as Board
    var position_comp := Component.require_comp(kelp, Position3DComponent) as Position3DComponent
    var closest: Character
    var closest_distance := INF
    var origin := query_box.to_world(position_comp.position_3d).get_center()
    for geometry_comp in board.intersect(_query_shape, origin):
        var candidate := geometry_comp.get_parent() as Character
        if not _can_target(candidate):
            continue
        var candidate_position_comp := Component.require_comp(candidate, Position3DComponent) as Position3DComponent
        var distance := absf(candidate_position_comp.position_3d.x - position_comp.position_3d.x)
        if distance < closest_distance:
            closest = candidate
            closest_distance = distance
    return closest

func _can_target(candidate: Character) -> bool:
    var board := (get_parent() as Entity).context as Board
    if not candidate or candidate.has_tag(&"headless") or candidate.has_tag(&"tangle_kelp_target"):
        return false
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
    var position_comp := Component.require_comp(candidate, Position3DComponent) as Position3DComponent
    return board.is_in_water(position_comp.position_3d)

func _spawn_target_splash() -> void:
    _spawn_splash(target, Vector2(0.8, 0.8))
    Global.audio_manager.play_sfx(&"plant_water")

func _spawn_finish_splashes() -> void:
    _spawn_splash(get_parent() as Character, Vector2(1.3, 1.3))
    Global.audio_manager.play_sfx(&"zombie_entering_water")

func _spawn_splash(character: Character, visual_scale: Vector2) -> void:
    var board := (get_parent() as Entity).context as Board
    var point := (Component.require_comp(character, Position3DComponent) as Position3DComponent).position_3d
    point.z = board.get_water_surface_z(point)
    var water_position := board.coord_3d_to_2d(point)
    var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
    splash.configure(visual_scale, character.z_index + 1)
    board.add_effect(splash, water_position)
    var drops := Global.entity_registry.create(&"planting_pool_particle", &"classic") as Node2D
    drops.z_as_relative = false
    drops.z_index = character.z_index + 1
    board.add_effect(drops, water_position)

func _finish() -> void:
    var board := (get_parent() as Entity).context as Board
    var kelp := get_parent() as Plant
    if is_instance_valid(target):
        _kill_target()
    _clear_grab_visual()
    board.remove_plant_entity(kelp)
    kelp.queue_free()

func _exit_tree() -> void:
    # 海草在抓取期间离场时，也让已锁定的存活目标直接消失。
    if phase != Phase.READY and is_instance_valid(target) and not target.is_queued_for_deletion():
        if GameplayQuery.is_alive(target):
            _kill_target()
    _clear_grab_visual()

func _kill_target() -> void:
    var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
    health_comp.kill({"source": get_parent(), "corpse_mode": &"remove"})

func _clear_grab_visual() -> void:
    if is_instance_valid(grab_visual):
        grab_visual.queue_free()
    grab_visual = null

func _target_position() -> Position3DComponent:
    return Component.require_comp(target, Position3DComponent) as Position3DComponent
