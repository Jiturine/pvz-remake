class_name SnorkelZombieMovementComponent extends ZombieGroundMovementComponent
## 潜水僵尸的移动组件

enum Phase {
	Walking,
	EnteringPool,
	Swimming,
	RisingToEat,
	Eating,
	Diving
}

# 潜泳时水面附近的受击体积高度（格）
const SUBMERGED_GEOMETRY_HEIGHT := 20.0 / 80.0

## 潜泳速度（格/秒）
var swim_speed := 0.3 * 100.0 / 80.0

## 当前移动阶段。
var phase := Phase.Walking

var _entry_splash_played := false
var _surface_geometry_offset := Vector3.ZERO
var _surface_geometry_half_extents := Vector3.ZERO

func _ready() -> void:
	var entry_zombie := get_parent() as SnorkelZombie
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	var zombie := get_parent() as SnorkelZombie
	zombie.attack_started.connect(_on_attack_started)
	zombie.walk_started.connect(_on_walk_started)
	zombie.jump_in_pool_splash.connect(_on_jump_in_pool_splash)
	zombie.jump_in_pool_end.connect(_on_jump_in_pool_end)
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	if not zombie.is_restoring:
		_surface_geometry_offset = geometry_comp.offset_3d
		_surface_geometry_half_extents = geometry_comp.half_extents
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as SnorkelZombie
	if zombie.animation_state == SnorkelZombie.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = SnorkelZombie.AnimationState.Walk

func _process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as SnorkelZombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	_update_row_change(delta, position_comp)
	match phase:
		Phase.Walking:
			_process_land_walk(position_comp)
			if board.is_in_water(position_comp.position_3d):
				_begin_pool_entry(zombie)
		Phase.EnteringPool:
			if _state_finished(zombie, &"JumpInPool"):
				_finish_pool_entry(zombie)
		Phase.Swimming:
			if zombie.has_tag(&"headless"):
				var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
				health_comp.take_damage(1800, {"source": zombie, "damage_type": &"normal"})
				return
			_move_direct(position_comp, zombie, swim_speed, delta)
			if not board.is_in_water(position_comp.position_3d):
				_leave_pool(zombie, position_comp)
		Phase.RisingToEat:
			if _state_finished(zombie, &"UpToEat"):
				phase = Phase.Eating
				zombie.animation_state = SnorkelZombie.AnimationState.Eat
		Phase.Diving:
			if _state_finished(zombie, &"BackToPool"):
				phase = Phase.Swimming
				zombie.animation_state = SnorkelZombie.AnimationState.Swim
				_set_submerged_geometry(zombie, true)
	if _ladder_phase != LadderPhase.None:
		_update_ladder_motion(delta, position_comp, zombie.direction)
	_apply_pool_clip(zombie, position_comp)

func initialize(data: Dictionary) -> void:
	speed_range = Vector2(0.66, 0.68) * 47.0 / 80.0
	super.initialize(data)
	swim_speed = data.get("swim_speed", swim_speed)

func save() -> Dictionary:
	var data := super.save()
	data["swim_speed"] = swim_speed
	data["phase"] = phase
	data["entry_splash_played"] = _entry_splash_played
	data["surface_geometry_offset"] = _surface_geometry_offset
	data["surface_geometry_half_extents"] = _surface_geometry_half_extents
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	swim_speed = data["swim_speed"]
	phase = data.get("phase", phase)
	_entry_splash_played = data.get("entry_splash_played", false)
	_surface_geometry_offset = data.get("surface_geometry_offset", _surface_geometry_offset)
	_surface_geometry_half_extents = data.get(
		"surface_geometry_half_extents", _surface_geometry_half_extents,
	)
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_animation_speed()
		var zombie := get_parent() as SnorkelZombie
		_set_submerged_geometry(zombie, phase == Phase.Swimming)
		_apply_pool_clip(zombie, Component.require_comp(zombie, Position3DComponent) as Position3DComponent)
	)

func can_attack_target(_target: Character) -> bool:
	if phase == Phase.Swimming:
		return _playback(get_parent() as SnorkelZombie).get_current_node() == &"Swim"
	return phase in [Phase.RisingToEat, Phase.Eating]

## 结束啃咬请求
func resume_movement_animation() -> void:
	var zombie := get_parent() as SnorkelZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	zombie.start_walk()

func _update_animation_speed() -> void:
	var zombie := get_parent() as SnorkelZombie
	var base_speed := _get_animation_ground_speed(&"Walk")
	if base_speed > 0.0:
		zombie.animation_tree.set(
			"parameters/StateMachine/Classic/Walk/TimeScale/scale",
			speed / base_speed / root_motion_animation_scale,
		)

func _process_land_walk(position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as SnorkelZombie
	if not zombie.animation_tree.active or zombie.is_attacking:
		return
	var offset: float = zombie.sample_ground_motion([&"Walk"], zombie.ground_node)
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(offset)
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()

func _begin_pool_entry(zombie: SnorkelZombie) -> void:
	phase = Phase.EnteringPool
	zombie.animation_state = SnorkelZombie.AnimationState.JumpInPool
	zombie.add_tag(&"entering_pool")
	zombie.shadow.hide()
	_entry_splash_played = false

func _finish_pool_entry(zombie: SnorkelZombie) -> void:
	phase = Phase.Swimming
	zombie.animation_state = SnorkelZombie.AnimationState.Swim
	zombie.remove_tag(&"entering_pool")
	_set_submerged_geometry(zombie, true)

func _leave_pool(zombie: SnorkelZombie, position_comp: Position3DComponent) -> void:
	phase = Phase.Walking
	zombie.animation_state = SnorkelZombie.AnimationState.Walk
	_set_submerged_geometry(zombie, false)
	position_comp.position_3d.x += zombie.direction * 15.0 / 80.0
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()
	zombie.shadow.show()
	zombie.clear_water_clip()
	_spawn_pool_splash()
	Global.audio_manager.play_sfx(&"plant_water")

func _move_direct(position_comp: Position3DComponent, zombie: Zombie, direct_speed: float, delta: float) -> void:
	position_comp.position_3d.x += zombie.direction * direct_speed * delta
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()

func _update_row_change(delta: float, position_comp: Position3DComponent) -> void:
	if not is_changing_row():
		return
	_advance_row_change(delta, position_comp)
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()

func _apply_pool_clip(zombie: SnorkelZombie, position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	if _ladder_phase != LadderPhase.None:
		zombie.set_water_visual(NAN)
		return
	if phase == Phase.Walking:
		zombie.set_water_visual(NAN)
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var entry_progress := _state_progress(zombie, &"JumpInPool") if phase == Phase.EnteringPool else 1.0
	# 跳水时从零升高到 10 像素，潜泳及上浮啃咬继续保留这一高度。
	position_comp.position_3d.z = surface + 10.0 / 80.0 * zombie.visual_scale * entry_progress
	position_comp.shadow_surface_z = surface
	position_comp.calc_position_2d()
	if phase == Phase.EnteringPool and entry_progress < 0.8:
		zombie.clear_water_clip()
		zombie.shadow.hide()
		return
	var point := Vector3(position_comp.position_3d.x, position_comp.position_3d.y, surface)
	var clip_offset := zombie.get_water_clip_offset_y()
	if phase == Phase.EnteringPool:
		# 跳水后段使用 -10 的裁剪高度；潜泳使用 -mAltitude-5。
		clip_offset += (5.0 - 10.0 * entry_progress) * zombie.visual_scale
	zombie.set_water_visual(board.coord_3d_to_2d(point).y + clip_offset)

func _spawn_pool_splash(visual_scale := Vector2(0.8, 0.8)) -> void:
	var zombie := get_parent() as Zombie
	var board := (get_parent() as Entity).context as Board
	var point := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_water_surface_z(point)
	var water_position := board.coord_3d_to_2d(point)
	var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
	splash.configure(visual_scale, zombie.z_index + 1)
	board.add_effect(splash, water_position)
	var drops := Global.entity_registry.create(&"planting_pool_particle", &"classic") as Node2D
	drops.z_as_relative = false
	drops.z_index = zombie.z_index + 1
	board.add_effect(drops, water_position)

func _playback(zombie: SnorkelZombie) -> AnimationNodeStateMachinePlayback:
	return zombie.animation_tree.get("parameters/StateMachine/Classic/playback") as AnimationNodeStateMachinePlayback

func _state_progress(zombie: SnorkelZombie, state: StringName) -> float:
	var playback := _playback(zombie)
	if playback.get_current_node() != state:
		return 0.0
	var state_length := playback.get_current_length()
	return clampf(playback.get_current_play_position() / state_length, 0.0, 1.0) if state_length > 0.0 else 0.0

func _state_finished(zombie: SnorkelZombie, state: StringName) -> bool:
	return _state_progress(zombie, state) >= 0.999

func _set_submerged_geometry(zombie: SnorkelZombie, submerged: bool) -> void:
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	var attack_comp := Component.require_comp(zombie, SnorkelZombieAttackComponent) as SnorkelZombieAttackComponent
	if submerged:
		var half_height := SUBMERGED_GEOMETRY_HEIGHT / 2.0
		geometry_comp.offset_3d = Vector3(_surface_geometry_offset.x, _surface_geometry_offset.y, half_height)
		geometry_comp.half_extents = Vector3(
			_surface_geometry_half_extents.x,
			_surface_geometry_half_extents.y,
			half_height,
		)
	else:
		geometry_comp.offset_3d = _surface_geometry_offset
		geometry_comp.half_extents = _surface_geometry_half_extents
	attack_comp.set_submerged(submerged)
	(geometry_comp.shape as BoxShape3D).size = geometry_comp.half_extents * 2.0

func _on_jump_in_pool_splash() -> void:
	if phase != Phase.EnteringPool or _entry_splash_played:
		return
	_entry_splash_played = true
	_spawn_pool_splash(Vector2(1.2, 0.8))
	Global.audio_manager.play_sfx(&"zombie_entering_water")

func _on_jump_in_pool_end() -> void:
	var zombie := get_parent() as SnorkelZombie
	if phase != Phase.EnteringPool:
		return
	_finish_pool_entry(zombie)

func _on_attack_started() -> void:
	if phase == Phase.Swimming:
		phase = Phase.RisingToEat
		(get_parent() as SnorkelZombie).animation_state = SnorkelZombie.AnimationState.UpToEat
	_set_submerged_geometry(get_parent() as SnorkelZombie, false)

func _on_walk_started() -> void:
	var zombie := get_parent() as SnorkelZombie
	if phase == Phase.RisingToEat:
		var playback := _playback(zombie)
		if playback.get_current_node() != &"UpToEat":
			phase = Phase.Swimming
			zombie.animation_state = SnorkelZombie.AnimationState.Swim
			_set_submerged_geometry(zombie, true)
			return
		# BackToPool 使用反向播放模式，其时间从零递增；对应姿态为总长减去上浮进度。
		var animation_position := maxf(playback.get_current_length() - playback.get_current_play_position(), 0.0)
		phase = Phase.Diving
		zombie.play_back_to_pool(animation_position)
	elif phase == Phase.Eating:
		phase = Phase.Diving
		zombie.play_back_to_pool()
