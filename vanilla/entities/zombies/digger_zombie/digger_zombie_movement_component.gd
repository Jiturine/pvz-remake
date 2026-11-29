class_name DiggerZombieMovementComponent extends MovementComponent
## 管理矿工的地下穿行、出土、眩晕、反向行走和入出水。

const TUNNEL_EXIT_X := (10.0 + 60.0 - 40.0) / 80.0
# 原版向右离场为 mPosX>850，换算脚底中心后比常规右边界多 110px。
const WALK_EXIT_MARGIN := 110.0 / 80.0

## 地面受击框的局部中心和半尺寸（格）
var normal_geometry_offset := Vector3(-1.0 / 80.0, 0.0, 115.0 / 160.0)
var normal_geometry_half_extents := Vector3(28.0 / 160.0, 0.15, 115.0 / 160.0)

## 地下受击框的局部中心和半尺寸（格）
var tunnel_geometry_offset := Vector3(-1.0 / 80.0, 0.0, 10.0 / 160.0)
var tunnel_geometry_half_extents := Vector3(28.0 / 160.0, 0.15, 10.0 / 160.0)

## 地下直线移动速度
var tunnel_speed := -1.0

## 出土后的根位移平均速度（格/秒）。
var walk_speed := 0.12 * 47.0 / 80.0

## 地下失去十字镐后的停顿时间（秒）
var pickaxe_pause_duration := 2.0

## 出土落地后，眩晕动画需要播放的轮数
var dizzy_cycles := 2

## 已经完成的眩晕动画轮数，动画内进度由本体保存
var dizzy_cycles_completed := 0
var axe_pause_left := 0.0
var _rise_elapsed := -1.0

var _water_active := false
var _target_row := -1
var _row_change_speed := 0.0

func _ready() -> void:
	var entry_zombie := get_parent() as DiggerZombie
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if tunnel_speed < 0.0:
		tunnel_speed = randf_range(0.66, 0.68) * 100.0 / 80.0
	_update_walk_animation_speed()
	Global.audio_manager.bind_sfx(self, &"digger_zombie", func() -> bool:
		var entity := get_parent() as Character
		return entity.placed and not entity.is_restoring and entity.context is Board and enabled and GameplayQuery.is_alive(entity) and entity.animation_state == DiggerZombie.AnimationState.Dig
	, true)
	var zombie := get_parent() as DiggerZombie
	zombie.dizzy_animation_cycle_end.connect(_on_dizzy_cycle_end)
	if not zombie.is_restoring and zombie.animation_state == DiggerZombie.AnimationState.Dig:
		zombie.add_tag(&"underground")
		zombie.add_tag(&"untargetable")
		_set_tunnel_geometry(zombie)

func _start_entry_animation() -> void:
	var zombie := get_parent() as DiggerZombie
	if zombie.animation_state == DiggerZombie.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = DiggerZombie.AnimationState.Dig
		zombie.add_tag(&"underground")
		zombie.add_tag(&"untargetable")
		_set_tunnel_geometry(zombie)

func _process(delta: float) -> void:
	_process_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	normal_geometry_offset = data.get("normal_geometry_offset", normal_geometry_offset)
	normal_geometry_half_extents = data.get("normal_geometry_half_extents", normal_geometry_half_extents)
	tunnel_geometry_offset = data.get("tunnel_geometry_offset", tunnel_geometry_offset)
	tunnel_geometry_half_extents = data.get("tunnel_geometry_half_extents", tunnel_geometry_half_extents)
	tunnel_speed = data.get("tunnel_speed", tunnel_speed)
	walk_speed = data.get("walk_speed", walk_speed)
	pickaxe_pause_duration = data.get("pickaxe_pause_duration", pickaxe_pause_duration)
	dizzy_cycles = data.get("dizzy_cycles", dizzy_cycles)

func save() -> Dictionary:
	var data := super.save()
	data["normal_geometry_offset"] = normal_geometry_offset
	data["normal_geometry_half_extents"] = normal_geometry_half_extents
	data["tunnel_geometry_offset"] = tunnel_geometry_offset
	data["tunnel_geometry_half_extents"] = tunnel_geometry_half_extents
	data["tunnel_speed"] = tunnel_speed
	data["walk_speed"] = walk_speed
	data["pickaxe_pause_duration"] = pickaxe_pause_duration
	data["dizzy_cycles"] = dizzy_cycles
	data["dizzy_cycles_completed"] = dizzy_cycles_completed
	data["axe_pause_left"] = axe_pause_left
	data["rise_elapsed"] = _rise_elapsed
	data["water_active"] = _water_active
	data["target_row"] = _target_row
	data["row_change_speed"] = _row_change_speed
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	normal_geometry_offset = data["normal_geometry_offset"]
	normal_geometry_half_extents = data["normal_geometry_half_extents"]
	tunnel_geometry_offset = data["tunnel_geometry_offset"]
	tunnel_geometry_half_extents = data["tunnel_geometry_half_extents"]
	tunnel_speed = data["tunnel_speed"]
	walk_speed = data["walk_speed"]
	pickaxe_pause_duration = data["pickaxe_pause_duration"]
	dizzy_cycles = data["dizzy_cycles"]
	dizzy_cycles_completed = data.get("dizzy_cycles_completed", 0)
	axe_pause_left = data.get("axe_pause_left", 0.0)
	_rise_elapsed = data["rise_elapsed"]
	_water_active = data.get("water_active", false)
	_target_row = data.get("target_row", -1)
	_row_change_speed = data.get("row_change_speed", 0.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_walk_animation_speed()
		if axe_pause_left > 0.0:
			(get_parent() as DiggerZombie).animation_tree.set("parameters/StateMachine/Dig/TimeScale/scale", 0.0)
		_update_water(0.0)
		if _rise_elapsed >= 0.0:
			_update_rise_visual()
	)

func enter_context(_context: Node) -> void:
	var zombie := get_parent() as DiggerZombie
	if not zombie.is_restoring and zombie.animation_state == DiggerZombie.AnimationState.Dig:
		zombie.start_digging_effect()

func exit_context() -> void:
	(get_parent() as DiggerZombie).stop_digging_effect()

func can_attack_target(_target: Character) -> bool:
	return (get_parent() as DiggerZombie).animation_state in [DiggerZombie.AnimationState.Walk, DiggerZombie.AnimationState.Eat]

func resume_movement_animation() -> void:
	if GameplayQuery.is_alive(get_parent() as DiggerZombie):
		(get_parent() as DiggerZombie).start_walk()

func lose_pickaxe() -> void:
	var zombie := get_parent() as DiggerZombie
	if zombie.animation_state == DiggerZombie.AnimationState.Dig:
		axe_pause_left = pickaxe_pause_duration
		zombie.animation_tree.set("parameters/StateMachine/Dig/TimeScale/scale", 0.0)

func move_to_adjacent_row(row_speed: float) -> void:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var candidates := board.get_adjacent_ground_rows(board.get_nearest_row(position_comp.position_3d))
	if not candidates.is_empty():
		move_to_row(candidates.pick_random(), row_speed)

func move_to_row(row: int, speed: float) -> void:
	_target_row = row
	_row_change_speed = speed

func is_changing_row() -> bool:
	return _target_row >= 0

func _update_walk_animation_speed() -> void:
	var zombie := get_parent() as DiggerZombie
	var animation := zombie.animation_player.get_animation(&"Walk")
	var track := animation.find_track("Body/BodyCorrect/_ground:position", Animation.TYPE_VALUE)
	var first: Vector2 = animation.track_get_key_value(track, 0)
	var last: Vector2 = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)
	var base_speed := (last.x - first.x) / animation.length / 80.0
	if base_speed > 0.0:
		zombie.animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", walk_speed / base_speed)

func _process_movement(delta: float) -> void:
	var zombie := get_parent() as DiggerZombie
	if not enabled:
		return
	if _rise_elapsed >= 0.0:
		_process_rising(delta)
		return
	if not GameplayQuery.is_alive(zombie):
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if axe_pause_left > 0.0:
		axe_pause_left = maxf(axe_pause_left - delta, 0.0)
		if axe_pause_left == 0.0:
			_start_rising(zombie)
		return
	if zombie.animation_state == DiggerZombie.AnimationState.Dig:
		position_comp.position_3d.x -= tunnel_speed * delta
		position_comp.snap_to_ground()
		if position_comp.position_3d.x <= TUNNEL_EXIT_X:
			position_comp.position_3d.x = TUNNEL_EXIT_X
			position_comp.calc_position_2d()
			_start_rising(zombie)
	elif zombie.animation_state == DiggerZombie.AnimationState.Walk:
		_update_row_change(delta)
		_update_ground_movement(zombie, position_comp)

func _update_row_change(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not is_changing_row():
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var target_y := board.coord_grid_to_3d(0, _target_row).y
	position_comp.position_3d.y = move_toward(position_comp.position_3d.y, target_y, _row_change_speed * delta)
	if is_equal_approx(position_comp.position_3d.y, target_y):
		_target_row = -1

func _update_ground_movement(zombie: DiggerZombie, position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var offset_2d: float = zombie.sample_ground_motion([&"Walk"], zombie.ground_node)
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(offset_2d)
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()
	if zombie.direction == Character.RIGHT and position_comp.position_3d.x > board.get_grid_right_boundary() + WALK_EXIT_MARGIN:
		zombie.queue_free()

func _start_rising(zombie: DiggerZombie) -> void:
	zombie.stop_digging_effect()
	zombie.direction = Character.RIGHT
	zombie.animation_state = DiggerZombie.AnimationState.Drill
	zombie.remove_tag(&"underground")
	_set_normal_geometry(zombie)
	Global.audio_manager.play_sfx(&"dirt_rise")
	Global.audio_manager.play_sfx(&"wakeup")
	zombie.spawn_rise_effect()
	_rise_elapsed = 0.0
	_update_rise_visual()

## 出土高度独立于动画长度；钻出、短暂停留和落地共 1.3 秒。
func _process_rising(delta: float) -> void:
	var zombie := get_parent() as DiggerZombie
	_rise_elapsed = minf(_rise_elapsed + delta, 1.3)
	_update_rise_visual()
	if _rise_elapsed >= 1.3:
		_rise_elapsed = -1.0
		zombie.remove_tag(&"untargetable")
		if GameplayQuery.is_alive(zombie):
			zombie.animation_state = DiggerZombie.AnimationState.Dizzy
			dizzy_cycles_completed = 0
	elif _rise_elapsed >= 1.0 and GameplayQuery.is_alive(zombie):
		zombie.animation_state = DiggerZombie.AnimationState.Landing

func _update_rise_visual() -> void:
	var zombie := get_parent() as DiggerZombie
	var board := zombie.context as Board
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var surface := position_comp.position_3d
	surface.z = board.get_ground_z(surface)
	var height: float
	if _rise_elapsed < 0.9:
		var progress := _rise_elapsed / 0.9
		height = lerpf(-120.0, 20.0, 1.0 - (1.0 - progress) * (1.0 - progress))
	else:
		var progress := clampf((_rise_elapsed - 1.0) / 0.3, 0.0, 1.0)
		height = lerpf(20.0, 0.0, progress * progress)
	position_comp.position_3d.z = surface.z + height / 80.0
	position_comp.shadow_surface_z = surface.z
	position_comp.calc_position_2d()
	# 最后 0.2 秒已脱离地表，解除底部遮罩。
	zombie.set_water_visual(board.coord_3d_to_2d(surface).y if _rise_elapsed < 1.1 else NAN)

func _set_tunnel_geometry(zombie: DiggerZombie) -> void:
	_set_geometry(zombie, tunnel_geometry_offset, tunnel_geometry_half_extents)

func _set_normal_geometry(zombie: DiggerZombie) -> void:
	_set_geometry(zombie, normal_geometry_offset, normal_geometry_half_extents)

func _set_geometry(zombie: DiggerZombie, offset: Vector3, half_extents: Vector3) -> void:
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	geometry_comp.clear_clip()
	geometry_comp.offset_3d = offset
	geometry_comp.half_extents = half_extents
	(geometry_comp.shape as BoxShape3D).size = half_extents * 2.0

func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as DiggerZombie
	if delta > 0.0 and (not enabled or not GameplayQuery.is_alive(zombie)):
		return
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	if zombie.animation_state in [DiggerZombie.AnimationState.Dig, DiggerZombie.AnimationState.Drill, DiggerZombie.AnimationState.Landing]:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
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
	var zombie := get_parent() as DiggerZombie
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

func _on_dizzy_cycle_end() -> void:
	var zombie := get_parent() as DiggerZombie
	if zombie.animation_state != DiggerZombie.AnimationState.Dizzy:
		return
	dizzy_cycles_completed += 1
	if dizzy_cycles_completed >= dizzy_cycles:
		zombie.start_walk()
