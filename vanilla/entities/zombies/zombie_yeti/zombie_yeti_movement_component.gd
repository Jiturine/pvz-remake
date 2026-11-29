class_name ZombieYetiMovementComponent extends MovementComponent
## 雪人僵尸的移动组件

var walk_speed := 0.4 * 47.0 / 80.0

var escape_speed := 0.8 * 47.0 / 80.0

## 转身逃跑前的随机等待范围（秒）
var escape_time_range := Vector2(15.0, 20.0)

var escape_time_left := 0.0
var escaping := false

var _water_active := false
var _target_row := -1
var _row_change_speed := 0.0

func _ready() -> void:
	var entry_zombie := get_parent() as ZombieYeti
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if not (get_parent() as ZombieYeti).is_restoring:
		escape_time_left = randf_range(escape_time_range.x, escape_time_range.y)
	_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as ZombieYeti
	if zombie.animation_state == ZombieYeti.AnimationState.Idle:
		zombie.start_walk()

func _process(delta: float) -> void:
	if not enabled or not GameplayQuery.is_alive(get_parent() as ZombieYeti):
		return
	_process_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	walk_speed = data.get("walk_speed", walk_speed)
	escape_speed = data.get("escape_speed", escape_speed)
	escape_time_range = data.get("escape_time_range", escape_time_range)

func save() -> Dictionary:
	return {
		"walk_speed": walk_speed,
		"escape_speed": escape_speed,
		"escape_time_range": escape_time_range,
		"escape_time_left": escape_time_left,
		"escaping": escaping,
		"water_active": _water_active,
		"target_row": _target_row,
		"row_change_speed": _row_change_speed,
	}

func restore(data: Dictionary) -> void:
	walk_speed = data["walk_speed"]
	escape_speed = data["escape_speed"]
	escape_time_range = data["escape_time_range"]
	escape_time_left = data["escape_time_left"]
	escaping = data["escaping"]
	_water_active = data.get("water_active", false)
	_target_row = data.get("target_row", -1)
	_row_change_speed = data.get("row_change_speed", 0.0)
	add_post_restore(func(_context: RestoreContext) -> void: _update_water(0.0))

func can_attack_target(_target: Character) -> bool:
	return (get_parent() as ZombieYeti).animation_state in [ZombieYeti.AnimationState.Walk, ZombieYeti.AnimationState.Eat]

func resume_movement_animation() -> void:
	if can_attack_target(null):
		(get_parent() as ZombieYeti).start_walk()

# 雪人的逃跑方向与横向速度不受换行影响
func move_to_row(row: int, row_speed: float) -> void:
	_target_row = row
	_row_change_speed = row_speed

func is_changing_row() -> bool:
	return _target_row >= 0

func move_to_adjacent_row(row_speed: float) -> void:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var candidates := board.get_adjacent_ground_rows(board.get_nearest_row(position_comp.position_3d))
	if not candidates.is_empty():
		move_to_row(candidates.pick_random(), row_speed)

func _update_animation_speed() -> void:
	var zombie := get_parent() as ZombieYeti
	var animation := zombie.animation_player.get_animation(&"Walk")
	var track := animation.find_track("Body/BodyCorrect/_ground:position", Animation.TYPE_VALUE)
	var first: Vector2 = animation.track_get_key_value(track, 0)
	var last: Vector2 = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)
	var base_speed := (last.x - first.x) / animation.length / 80.0
	var speed := escape_speed if escaping else walk_speed
	zombie.animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", speed / base_speed / zombie.visual_scale)

func _update_row_change(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not is_changing_row():
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var target_y := board.coord_grid_to_3d(0, _target_row).y
	position_comp.position_3d.y = move_toward(position_comp.position_3d.y, target_y, _row_change_speed * delta)
	if is_equal_approx(position_comp.position_3d.y, target_y):
		_target_row = -1
		_row_change_speed = 0.0

func _process_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as ZombieYeti
	if zombie.is_attacking:
		return
	_update_row_change(delta)
	if not escaping and zombie.faction == Character.Faction.Zombie and not GameplayQuery.is_dying(zombie):
		escape_time_left -= delta
		if escape_time_left <= 0.0:
			escaping = true
			zombie.direction = Character.RIGHT
			_update_animation_speed()
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var ground_offset := zombie.sample_ground_motion([&"Walk"], zombie.ground_node)
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(ground_offset)
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()
	position_comp.calc_position_2d()
	if escaping and position_comp.position_3d.x > board.get_grid_right_boundary():
		zombie.queue_free()

func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as Zombie
	
	if delta > 0.0 and (not enabled or not GameplayQuery.is_alive(zombie)):
		return
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if not board:
		return
	var in_water := board.is_in_water(position_comp.position_3d)

	if delta > 0.0 and not zombie.is_restoring and in_water and not _water_active:
		_spawn_pool_splash()
		Global.audio_manager.play_sfx(&"zombie_splash")
	if not in_water and not _water_active:
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var depth := 40.0 / 80.0 * zombie.visual_scale
	var target_z := surface - depth if in_water else board.get_ground_z(position_comp.position_3d)
	position_comp.position_3d.z = move_toward(position_comp.position_3d.z, target_z, depth / 0.4 * delta)
	_water_active = in_water or not is_equal_approx(position_comp.position_3d.z, target_z)
	position_comp.shadow_surface_z = surface
	position_comp.calc_position_2d()
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	if _water_active:
		geometry_comp.clip_bottom(surface - position_comp.position_3d.z)
		var point := position_comp.position_3d
		point.z = surface
		zombie.set_water_visual(board.coord_3d_to_2d(point).y + zombie.get_water_clip_offset_y())
	else:
		geometry_comp.clear_clip()
		zombie.set_water_visual(NAN)

func _spawn_pool_splash() -> void:
	var zombie := get_parent() as Zombie
	var board := (get_parent() as Entity).context as Board
	var point := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_water_surface_z(point)
	var water_position := board.coord_3d_to_2d(point)
	var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
	splash.configure(Vector2(0.8, 0.8), zombie.z_index + 1)
	board.add_effect(splash, water_position)
	var drops := Global.entity_registry.create(&"planting_pool_particle", &"classic") as Node2D
	drops.z_as_relative = false
	drops.z_index = zombie.z_index + 1
	board.add_effect(drops, water_position)
