class_name PoleVaultingZombieMovementComponent extends ZombieGroundMovementComponent
## 撑杆僵尸的移动组件

enum Phase {
	PreVault,
	InVault,
	PostVault
}

const _REQUIRED_PLANT_OVERLAP_X := 20.0 / 80.0

const _VAULT_GIZMO_COLOR := Color(1.0, 0.15, 0.85)

# 动画固定前移（结算为世界坐标）
const _JUMP_VISUAL_DISTANCE := 150.0 / 80.0

const _AIRBORNE_LIFT := 0.9

const _AIRBORNE_HALF_HEIGHT := 0.3

const _VAULT_BLOCK_PROGRESS := 0.65

## 跳跃检测框相对实体原点的中心（格）
var vault_query_offset := Vector3((6.0 - 82.78548) / 80.0, 0.0, 110.0 / 160.0)

## 动画自身前冲之外，逻辑落点与植物原点的距离（格）
var landing_clearance := 122.78548 / 80.0

## 被高坚果阻挡时，落点与植物原点的距离（格）
var blocked_landing_offset := 42.78548 / 80.0

## 越过植物后的步行速度范围（格/秒）
var post_vault_speed_range := Vector2(0.23, 0.37) * 47.0 / 80.0

## 普通游泳时根节点相对水面的下沉深度（像素）
var pool_sink_depth_px := 40.0

## 当前跳跃阶段，供本类状态组件判断控制资格。
var phase: Phase = Phase.PreVault

var _water_active := false
var _logical_landing_x := 0.0
var _blocked_landing_x := 0.0
var _jump_start_x := 0.0
var _vault_blocked := false
var _vault_block_effect_position := Vector2.ZERO
var _query_shape: BoxShape3D
var _vault_gizmo_id := -1
var _base_geometry_offset := Vector3.ZERO
var _base_half_extents := Vector3.ZERO

func _ready() -> void:
	_create_query_shape()
	var zombie := get_parent() as PoleVaultingZombie
	if not zombie.is_restoring:
		zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	zombie.mowed_started.connect(_on_mowed_started)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()
	if not zombie.is_restoring:
		var geometry_comp := Component.get_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
		if geometry_comp:
			_base_geometry_offset = geometry_comp.offset_3d
			_base_half_extents = geometry_comp.half_extents
		_apply_phase_state()

func _start_entry_animation() -> void:
	var zombie := get_parent() as PoleVaultingZombie
	if zombie.animation_state == PoleVaultingZombie.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = PoleVaultingZombie.AnimationState.Run

func _process(delta: float) -> void:
	var zombie := get_parent() as PoleVaultingZombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	_process_movement(delta)
	_update_water(delta)

## 配置跳前速度、跳后速度范围以及检测和落点距离。
func initialize(data: Dictionary) -> void:
	speed_range = Vector2(0.66, 0.68) * 47.0 / 80.0
	super.initialize(data)
	pool_sink_depth_px = data.get("pool_sink_depth_px", pool_sink_depth_px)
	post_vault_speed_range = data.get("post_vault_speed_range", post_vault_speed_range)
	vault_query_offset = data.get("vault_query_offset", vault_query_offset)
	landing_clearance = data.get("landing_clearance", landing_clearance)
	blocked_landing_offset = data.get("blocked_landing_offset", blocked_landing_offset)

func save() -> Dictionary:
	var data := super.save()
	data["pool_sink_depth_px"] = pool_sink_depth_px
	data["post_vault_speed_range"] = post_vault_speed_range
	data["water_active"] = _water_active
	data["vault_query_offset"] = vault_query_offset
	data["landing_clearance"] = landing_clearance
	data["blocked_landing_offset"] = blocked_landing_offset
	data["phase"] = phase
	data["logical_landing_x"] = _logical_landing_x
	data["blocked_landing_x"] = _blocked_landing_x
	data["jump_start_x"] = _jump_start_x
	data["vault_blocked"] = _vault_blocked
	data["vault_block_effect_position"] = _vault_block_effect_position
	data["base_geometry_offset"] = _base_geometry_offset
	data["base_half_extents"] = _base_half_extents
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	pool_sink_depth_px = data["pool_sink_depth_px"]
	post_vault_speed_range = data.get("post_vault_speed_range", post_vault_speed_range)
	_water_active = data.get("water_active", false)
	vault_query_offset = data.get("vault_query_offset", vault_query_offset)
	landing_clearance = data.get("landing_clearance", landing_clearance)
	blocked_landing_offset = data.get("blocked_landing_offset", blocked_landing_offset)
	phase = data["phase"]
	_logical_landing_x = data["logical_landing_x"]
	_blocked_landing_x = data.get("blocked_landing_x", _logical_landing_x)
	_jump_start_x = data["jump_start_x"]
	_vault_blocked = data.get("vault_blocked", false)
	_vault_block_effect_position = data.get("vault_block_effect_position", Vector2.ZERO)
	_base_geometry_offset = data["base_geometry_offset"]
	_base_half_extents = data["base_half_extents"]
	_create_query_shape()
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_animation_speed()
		_apply_phase_state()
		_update_water(0.0)
	)

func enter_context(_context: Node) -> void:
	if phase != Phase.PreVault or _vault_gizmo_id != -1:
		return
	_vault_gizmo_id = Global.gizmo_manager.add_box(
		self,
		_get_vault_gizmo_center,
		func() -> Vector3: return _get_vault_query_box().get_half_extents(),
		_VAULT_GIZMO_COLOR,
		&"custom",
	)

func exit_context() -> void:
	_unregister_vault_gizmo()

## 结束啃咬等表现后，根据跳跃阶段恢复移动动画。
func resume_movement_animation() -> void:
	var zombie := get_parent() as PoleVaultingZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed or phase == Phase.InVault:
		return
	zombie.start_walk()

# 按当前阶段的平均根位移速度和视觉缩放，同步奔跑与行走动画倍率。
func _update_animation_speed() -> void:
	var character := get_parent() as Character
	var animation_name := &"walk" if phase == Phase.PostVault else &"run"
	var base_speed := _get_animation_ground_speed(animation_name)
	if base_speed <= 0.0:
		return
	var time_scale := speed / base_speed / root_motion_animation_scale
	for path in [
		&"parameters/StateMachine/Run/TimeScale/scale",
		&"parameters/StateMachine/Walk/TimeScale/scale",
	]:
		character.animation_tree.set(path, time_scale)

## 消费奔跑或行走动画根位移，并推进换行、攀梯与横向位置。
func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	_update_row_change(delta)
	var zombie := get_parent() as PoleVaultingZombie
	if not zombie.animation_tree.active:
		return
	if zombie.is_attacking:
		return
	var ground_offset_2d: float = zombie.sample_ground_motion([&"run", &"walk"], zombie.ground_node)
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(ground_offset_2d)
	if _ladder_phase == LadderPhase.None:
		if not _water_active and not board.is_in_water(position_comp.position_3d):
			position_comp.snap_to_ground()
	else:
		_update_ladder_motion(delta, position_comp, zombie.direction)
	position_comp.calc_position_2d()
	if zombie.faction == Character.Faction.Plant \
			and position_comp.position_3d.x > board.get_grid_right_boundary():
		zombie.queue_free()

## 按指定速度靠近目标行，抵达后结束换行。
func _update_row_change(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not is_changing_row():
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	_advance_row_change(delta, position_comp)
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()

func _process_movement(delta: float) -> void:
	var zombie := get_parent() as PoleVaultingZombie
	# 首次入场可能尚未求值到 Run；等正常奔跑开始后再检测起跳。
	if phase == Phase.PreVault and _ladder_phase == LadderPhase.None and zombie.get_current_animation_info().anim_name == &"run":
		var plant := _detect_vault_target()
		if plant:
			if yield_to_ladder(plant):
				_process_ground_movement(delta)
				return
			_start_vault(plant)
			return
	if phase == Phase.InVault:
		_update_vault()
	else:
		_process_ground_movement(delta)

func _start_vault(plant: Plant) -> void:
	var zombie := get_parent() as PoleVaultingZombie
	var position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
	var plant_position_comp := Component.get_comp(plant, Position3DComponent) as Position3DComponent
	_jump_start_x = position_comp.position_3d.x
	var direction: int = zombie.direction
	_logical_landing_x = plant_position_comp.position_3d.x - direction * landing_clearance
	_blocked_landing_x = plant_position_comp.position_3d.x - direction * blocked_landing_offset
	_vault_blocked = plant.has_tag(&"blocks_vault")
	_vault_block_effect_position = plant.global_position + Vector2(20.0, -20.0)
	phase = Phase.InVault
	_unregister_vault_gizmo()
	zombie.is_attacking = false
	zombie.add_tag(&"off_ground")
	zombie.animation_state = PoleVaultingZombie.AnimationState.Jump
	zombie.shadow.hide()
	_set_attack_enabled(false)

func _update_vault() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as PoleVaultingZombie
	var position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
	var playback := zombie.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if playback.get_current_node() != &"Jump":
		return
	var progress := _state_progress(zombie, &"Jump")
	position_comp.position_3d.x = lerpf(_jump_start_x, _logical_landing_x, progress)
	# 动画自带前移和腾空；地面基准按实际身体所在的横向位置采样。
	var surface_position := position_comp.position_3d
	surface_position.x += zombie.direction * _JUMP_VISUAL_DISTANCE * progress
	position_comp.position_3d.z = board.get_ground_z(surface_position)
	position_comp.shadow_surface_z = position_comp.position_3d.z
	position_comp.calc_position_2d()
	_update_airborne_geometry(progress, sin(PI * progress))
	if _vault_blocked and progress >= _VAULT_BLOCK_PROGRESS:
		Global.audio_manager.play_sfx(&"bonk")
		var block_effect := Global.entity_registry.create(&"tallnut_block") as TallnutBlock
		board.add_effect(block_effect, _vault_block_effect_position)
		_finish_vault(position_comp, _blocked_landing_x)
	elif progress >= 1.0 - 0.0001:
		_finish_vault(position_comp, _logical_landing_x + zombie.direction * _JUMP_VISUAL_DISTANCE)

## 先清除跳跃末帧的身体偏移，再提交落点，避免同一帧重复前移。
func _finish_vault(position_comp: Position3DComponent, landing_x: float) -> void:
	var zombie := get_parent() as PoleVaultingZombie
	zombie.start_walk(true)
	zombie.hide_pole()
	position_comp.position_3d.x = landing_x
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()
	phase = Phase.PostVault
	_vault_blocked = false
	zombie.remove_tag(&"off_ground")
	_restore_geometry()
	zombie.shadow.show()
	speed = _sample_speed(post_vault_speed_range)
	_set_attack_enabled(true)

func _state_progress(zombie: PoleVaultingZombie, state: StringName) -> float:
	var playback := zombie.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if playback.get_current_node() != state:
		return 0.0
	var state_length := playback.get_current_length()
	return clampf(playback.get_current_play_position() / state_length, 0.0, 1.0) if state_length > 0.0 else 0.0

func _detect_vault_target() -> Plant:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as PoleVaultingZombie
	if zombie.has_tag(&"headless"):
		return null
	var position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
	if not position_comp or not board:
		return null
	var query_origin := _get_vault_query_box().to_world(
		position_comp.position_3d, zombie.get_mirror_sign() < 0.0,
	).get_center()
	for geometry_comp in board.intersect(_query_shape, query_origin):
		if not _has_required_horizontal_overlap(geometry_comp, query_origin):
			continue
		var plant := geometry_comp.get_parent() as Plant
		if plant == null or plant.has_tag(&"airborne") or not GameplayQuery.is_alive(plant):
			continue
		return plant
	return null

func _has_required_horizontal_overlap(geometry_comp: GeometryComponent, query_origin: Vector3) -> bool:
	if geometry_comp == null:
		return false
	var target_half_width := 0.0
	if geometry_comp.shape is BoxShape3D:
		target_half_width = (geometry_comp.shape as BoxShape3D).size.x * 0.5
	elif geometry_comp.shape is SphereShape3D:
		target_half_width = (geometry_comp.shape as SphereShape3D).radius
	else:
		return true
	var target_center_x := geometry_comp.get_center_3d().x
	var query_half_width := _get_vault_query_box().get_half_extents().x
	var overlap := minf(
		query_origin.x + query_half_width,
		target_center_x + target_half_width,
	) - maxf(
		query_origin.x - query_half_width,
		target_center_x - target_half_width,
	)
	return overlap + 0.00001 >= _REQUIRED_PLANT_OVERLAP_X

func _update_airborne_geometry(progress: float, height_factor: float) -> void:
	var zombie := get_parent() as PoleVaultingZombie
	var geometry_comp := Component.get_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	if geometry_comp and geometry_comp.shape is BoxShape3D:
		geometry_comp.clear_clip()
		# 世界前移换算为朝向相关的局部偏移。
		var travel_x := zombie.direction * _JUMP_VISUAL_DISTANCE / zombie.get_mirror_sign()
		geometry_comp.offset_3d = _base_geometry_offset + Vector3(
			travel_x * progress,
			0,
			_AIRBORNE_LIFT * height_factor,
		)
		geometry_comp.half_extents.z = lerpf(_base_half_extents.z, _AIRBORNE_HALF_HEIGHT, height_factor)
		(geometry_comp.shape as BoxShape3D).size = geometry_comp.half_extents * 2.0

func _restore_geometry() -> void:
	var geometry_comp := Component.get_comp(get_parent(), BoxGeometryComponent) as BoxGeometryComponent
	if geometry_comp and geometry_comp.shape is BoxShape3D:
		geometry_comp.clear_clip()
		geometry_comp.offset_3d = _base_geometry_offset
		geometry_comp.half_extents = _base_half_extents
		(geometry_comp.shape as BoxShape3D).size = geometry_comp.half_extents * 2.0

func _set_attack_enabled(value: bool) -> void:
	var attack_comp := Component.get_comp(get_parent(), ZombieBiteAttackComponent) as ZombieBiteAttackComponent
	if attack_comp:
		attack_comp.set_blocked(&"pole_vaulting", not value)

func _apply_phase_state() -> void:
	var zombie := get_parent() as PoleVaultingZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		zombie.shadow.hide()
		_set_attack_enabled(false)
		return
	if phase == Phase.PreVault:
		zombie.animation_state = PoleVaultingZombie.AnimationState.Run
		_set_attack_enabled(false)
	elif phase == Phase.InVault:
		zombie.add_tag(&"off_ground")
		zombie.animation_state = PoleVaultingZombie.AnimationState.Jump
		zombie.shadow.hide()
		_set_attack_enabled(false)
	else:
		zombie.remove_tag(&"off_ground")
		zombie.hide_pole()
		zombie.animation_state = PoleVaultingZombie.AnimationState.Walk
		_set_attack_enabled(true)
		_update_animation_speed()

func _create_query_shape() -> void:
	_query_shape = BoxShape3D.new()
	_query_shape.size = _get_vault_query_box().bounds.size

func _get_vault_query_box() -> BoxRange3D:
	return BoxRange3D.from_center_half_extents(
		vault_query_offset,
		Vector3(70.0 / 160.0, 0.15, 110.0 / 160.0),
	)

func _get_vault_gizmo_center() -> Vector3:
	var zombie := get_parent() as PoleVaultingZombie
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	return _get_vault_query_box().to_world(
		position_comp.position_3d, zombie.get_mirror_sign() < 0.0,
	).get_center()

func _unregister_vault_gizmo() -> void:
	if _vault_gizmo_id == -1:
		return
	Global.gizmo_manager.remove(_vault_gizmo_id)
	_vault_gizmo_id = -1

# 此类型的入出水过渡独立保存在移动组件中，不依赖公共移动父类。
func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as PoleVaultingZombie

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
	var depth := pool_sink_depth_px / 80.0 * zombie.visual_scale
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

## 在当前水面位置生成涟漪、水花和水滴。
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

func _on_mowed_started() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as PoleVaultingZombie
	var was_vaulting := phase == Phase.InVault
	if phase == Phase.InVault:
		var position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
		var playback := zombie.animation_tree.get(
			"parameters/StateMachine/playback"
		) as AnimationNodeStateMachinePlayback
		if position_comp and playback.get_current_node() == &"Jump":
			var progress := _state_progress(zombie, &"Jump")
			position_comp.position_3d.x += zombie.direction * _JUMP_VISUAL_DISTANCE * progress
			if not _water_active and not board.is_in_water(position_comp.position_3d):
				position_comp.snap_to_ground()
			position_comp.calc_position_2d()
	_restore_geometry()
	zombie.remove_tag(&"off_ground")
	_set_attack_enabled(false)

	if not was_vaulting:
		return
	var playback := zombie.animation_tree.get(
		"parameters/StateMachine/playback"
	) as AnimationNodeStateMachinePlayback
	if playback:
		zombie.animation_state = PoleVaultingZombie.AnimationState.Walk
		playback.start(&"Walk", true)
		zombie.animation_tree.advance(0.0)
		zombie.animation_state = PoleVaultingZombie.AnimationState.Mowed
		playback.start(&"Mowed", true)
		zombie.animation_tree.advance(0.0)
