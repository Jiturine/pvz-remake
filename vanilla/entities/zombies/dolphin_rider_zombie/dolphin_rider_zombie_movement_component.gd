class_name DolphinRiderZombieMovementComponent extends ZombieGroundMovementComponent
## 海豚僵尸的移动组件

enum Phase {
	WalkingDolphin,
	EnteringPool,
	Riding,
	Jumping,
	Swimming,
	WalkingWithoutDolphin
}

const _REQUIRED_PLANT_OVERLAP_X := 20.0 / 80.0

## 失去海豚后的游泳与步行速度范围（格/秒）
var slow_speed_range := Vector2(0.23, 0.37) * 47.0 / 80.0

## 入水动画结束时提交的横向位移（格）
var entry_shift := 70.0 / 80.0

## 正常跨越结束时额外提交的横向位移（格），不是整段跳跃距离
var jump_distance := 94.0 / 80.0

## 跨越水花出现前的前进速度（格/秒）
var jump_forward_speed := 0.5 * 100.0 / 80.0

## 失去海豚后的水中下沉深度（格）
var pool_sink_depth := 50.0 / 80.0

## 离水时的初始下沉深度（格）
var pool_exit_depth := 40.0 / 80.0

## 离水后升回陆地的速度（格）
var pool_exit_rise_speed := 100.0 / 80.0

## 骑乘时检测前方可跨越植物的范围，使用本体局部 3D 坐标。
var jump_query_box := BoxRange3D.from_center_half_extents(
	Vector3(-59.0 / 80.0, 0.0, 110.0 / 160.0),
	Vector3(70.0 / 160.0, 0.15, 110.0 / 160.0),
):
	set(value):
		jump_query_box = value
		if _query_shape != null:
			_query_shape.size = value.bounds.size

## 当前移动阶段。
var phase := Phase.WalkingDolphin

var _entry_splash_played := false
var _jump_splash_played := false
var _jump_blocked := false
var _jump_block_x := 0.0
var _jump_block_effect_position := Vector2.ZERO
var _exit_depth := 0.0
var _query_shape: BoxShape3D
var _jump_gizmo_id := -1

func _ready() -> void:
	var entry_zombie := get_parent() as DolphinRiderZombie
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	var zombie := get_parent() as DolphinRiderZombie
	zombie.jump_in_pool_splash.connect(_on_jump_in_pool_splash)
	zombie.dolphin_jump_splash.connect(_on_dolphin_jump_splash)
	zombie.dolphin_jump_end.connect(_on_dolphin_jump_end)
	if not zombie.is_restoring:
		_set_attack_enabled(false)
		_sync_attack_phase()
	_create_query_shape()
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as DolphinRiderZombie
	if zombie.animation_state == DolphinRiderZombie.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = DolphinRiderZombie.AnimationState.WalkDolphin

func _process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as DolphinRiderZombie
	if not GameplayQuery.is_alive(zombie):
		_apply_death_visual(zombie)
		return
	# 海草阻塞位移后仍更新水面裁剪，不把外部下沉写回正常游泳高度。
	if zombie.has_tag(&"tangle_kelp_target"):
		_apply_pool_clip(zombie, Component.require_comp(zombie, Position3DComponent) as Position3DComponent)
		return
	if not enabled or zombie.is_mowed:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	_update_row_change(delta, position_comp)
	match phase:
		Phase.WalkingDolphin:
			_update_exit_height(delta)
			_process_root_motion(position_comp, zombie)
			if board.is_in_water(position_comp.position_3d):
				_begin_pool_entry(zombie)
		Phase.EnteringPool:
			_update_pool_entry(zombie, position_comp)
		Phase.Riding:
			_move_direct(position_comp, zombie, speed * 100.0 / 47.0, delta)
			if not board.is_in_water(position_comp.position_3d):
				_leave_pool_with_dolphin(zombie, position_comp)
				_apply_pool_clip(zombie, position_comp)
				return
			var target := _detect_jump_target(position_comp, zombie)
			if target:
				_begin_jump(zombie, target)
		Phase.Jumping:
			_update_jump(zombie, position_comp, delta)
		Phase.Swimming:
			_process_root_motion(position_comp, zombie)
			if not board.is_in_water(position_comp.position_3d):
				_leave_pool(zombie, position_comp)
		Phase.WalkingWithoutDolphin:
			_update_exit_height(delta)
			_process_root_motion(position_comp, zombie)
			if board.is_in_water(position_comp.position_3d):
				# 失去海豚后再进入水格，直接恢复游泳，不重新获得海豚。
				phase = Phase.Swimming
				zombie.animation_state = DolphinRiderZombie.AnimationState.Swim
				_exit_depth = 0.0
				_update_animation_speed()
				_set_attack_enabled(true)
	_sync_height(position_comp)
	if _ladder_phase != LadderPhase.None:
		_update_ladder_motion(delta, position_comp, zombie.direction)
	_apply_pool_clip(zombie, position_comp)

func initialize(data: Dictionary) -> void:
	# 原版携带海豚时 mVelX 为 0.89～0.91，根位移换算为 mVelX × 47/80 格/秒。
	speed_range = Vector2(0.89, 0.91) * 47.0 / 80.0
	super.initialize(data)
	slow_speed_range = data.get("slow_speed_range", slow_speed_range)
	entry_shift = data.get("entry_shift", entry_shift)
	jump_distance = data.get("jump_distance", jump_distance)
	jump_forward_speed = data.get("jump_forward_speed", jump_forward_speed)
	pool_sink_depth = data.get("pool_sink_depth", pool_sink_depth)
	pool_exit_depth = data.get("pool_exit_depth", pool_exit_depth)
	pool_exit_rise_speed = data.get("pool_exit_rise_speed", pool_exit_rise_speed)
	jump_query_box = data.get("jump_query_box", jump_query_box)

func save() -> Dictionary:
	var data := super.save()
	data["slow_speed_range"] = slow_speed_range
	data["entry_shift"] = entry_shift
	data["jump_distance"] = jump_distance
	data["jump_forward_speed"] = jump_forward_speed
	data["pool_sink_depth"] = pool_sink_depth
	data["pool_exit_depth"] = pool_exit_depth
	data["pool_exit_rise_speed"] = pool_exit_rise_speed
	data["jump_query_center"] = jump_query_box.get_center()
	data["jump_query_half_extents"] = jump_query_box.get_half_extents()
	data["phase"] = phase
	data["entry_splash_played"] = _entry_splash_played
	data["jump_splash_played"] = _jump_splash_played
	data["jump_blocked"] = _jump_blocked
	data["jump_block_x"] = _jump_block_x
	data["jump_block_effect_position"] = _jump_block_effect_position
	data["exit_depth"] = _exit_depth
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	slow_speed_range = data["slow_speed_range"]
	entry_shift = data["entry_shift"]
	jump_distance = data["jump_distance"]
	jump_forward_speed = data["jump_forward_speed"]
	pool_sink_depth = data["pool_sink_depth"]
	pool_exit_depth = data["pool_exit_depth"]
	pool_exit_rise_speed = data["pool_exit_rise_speed"]
	jump_query_box = BoxRange3D.from_center_half_extents(data["jump_query_center"], data["jump_query_half_extents"])
	phase = data.get("phase", phase)
	_entry_splash_played = data.get("entry_splash_played", false)
	_jump_splash_played = data.get("jump_splash_played", false)
	_jump_blocked = data.get("jump_blocked", false)
	_jump_block_x = data.get("jump_block_x", 0.0)
	_jump_block_effect_position = data.get("jump_block_effect_position", Vector2.ZERO)
	_exit_depth = data.get("exit_depth", 0.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		var board := (get_parent() as Entity).context as Board
		_update_animation_speed()

		var zombie := get_parent() as DolphinRiderZombie
		# 裁剪区间直接读取动画进度，恢复时先落实本体设置的定位请求。
		zombie.animation_tree.advance(0.0)
		if phase == Phase.Riding:
			zombie.body.position = Vector2(-zombie.direction * entry_shift * 80.0, 0.0)
		elif phase == Phase.Jumping:
			var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
			zombie.body.position = Vector2(
				-zombie.direction * (entry_shift + position_comp.position_3d.z - board.get_water_surface_z(position_comp.position_3d)) * 80.0,
				0.0,
			)
		else:
			zombie.body.position = Vector2.ZERO
		_sync_attack_phase()
		_set_attack_enabled(phase == Phase.Swimming)
		var restored_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		_sync_height(restored_position_comp)
		_apply_pool_clip(zombie, restored_position_comp)
	)

func enter_context(_context: Node) -> void:
	if not (get_parent() as DolphinRiderZombie).is_restoring:
		Global.audio_manager.play_sfx(&"dolphin_appears")
	if _jump_gizmo_id == -1:
		_jump_gizmo_id = Global.gizmo_manager.add_box(
			get_parent(),
			_get_jump_gizmo_center,
			_get_jump_gizmo_half_extents,
			func(): return Color.ORANGE,
			&"attack",
		)

func exit_context() -> void:
	if _jump_gizmo_id != -1:
		Global.gizmo_manager.remove(_jump_gizmo_id)
		_jump_gizmo_id = -1

func can_attack_target(_target: Character) -> bool:
	return phase == Phase.Swimming

## 结束啃咬后恢复失去海豚时的游泳动画。
func resume_movement_animation() -> void:
	var zombie := get_parent() as DolphinRiderZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	zombie.start_walk()

func _update_animation_speed() -> void:
	var zombie := get_parent() as DolphinRiderZombie
	var state_name := &"WalkDolphin"
	if phase == Phase.Swimming:
		state_name = &"Swim"
	elif phase == Phase.WalkingWithoutDolphin:
		state_name = &"Walk"
	var base_speed := _get_animation_ground_speed(state_name)
	if base_speed > 0.0:
		zombie.animation_tree.set(
			"parameters/StateMachine/%s/TimeScale/scale" % state_name,
			speed / base_speed / root_motion_animation_scale,
		)

func _begin_pool_entry(zombie: DolphinRiderZombie) -> void:
	phase = Phase.EnteringPool
	zombie.animation_state = DolphinRiderZombie.AnimationState.JumpInPool
	zombie.add_tag(&"entering_pool")
	zombie.shadow.hide()
	_entry_splash_played = false
	zombie.clear_water_clip()
	_set_attack_enabled(false)

func _update_pool_entry(zombie: DolphinRiderZombie, position_comp: Position3DComponent) -> void:
	var progress := _state_progress(zombie, &"JumpInPool")
	if progress < 1.0:
		return
	position_comp.position_3d.x += zombie.direction * entry_shift
	position_comp.calc_position_2d()
	# 原版提交 70px 逻辑位移后，用反向绘制偏移保持入水动画末帧连续。
	zombie.body.position.x = -zombie.direction * (entry_shift * 80.0)
	zombie.body.position.y = 0.0
	# 原版沿用同一个 mVelX；骑乘直接移动，100 tick/秒，不再经过根位移的 47 系数。
	# 当前步行格速 = mVelX × 47/80，因此换为骑乘格速时乘 100/47；不重新随机。
	speed *= 100.0 / 47.0
	phase = Phase.Riding
	zombie.animation_state = DolphinRiderZombie.AnimationState.Ride
	_exit_depth = 0.0
	zombie.remove_tag(&"entering_pool")
	_sync_attack_phase()

func _begin_jump(zombie: DolphinRiderZombie, target: Plant) -> void:
	phase = Phase.Jumping
	zombie.animation_state = DolphinRiderZombie.AnimationState.DolphinJump
	zombie.add_tag(&"off_ground")
	_jump_blocked = target.has_tag(&"blocks_vault")
	var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
	_jump_block_x = target_position_comp.position_3d.x - zombie.direction * 15.0 / 80.0
	_jump_block_effect_position = target.global_position + Vector2(20.0, -20.0)
	_jump_splash_played = false
	zombie.clear_water_clip()
	_set_attack_enabled(false)
	Global.audio_manager.play_sfx(&"dolphin_before_jumping")
	Global.audio_manager.play_sfx(&"plant_water")

func _update_jump(zombie: DolphinRiderZombie, position_comp: Position3DComponent, delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var progress := _state_progress(zombie, &"DolphinJump")
	if _jump_blocked and progress >= 0.3:
		_finish_blocked_jump(zombie, position_comp)
		return
	if not _jump_splash_played:
		position_comp.position_3d.x += zombie.direction * jump_forward_speed * delta
	var jump_height := minf(progress / 0.55, 1.0) * 10.0 / 80.0
	position_comp.position_3d.z = board.get_water_surface_z(position_comp.position_3d) + jump_height
	zombie.body.position.x = -zombie.direction * (entry_shift + jump_height) * 80.0
	position_comp.calc_position_2d()

func _finish_dolphin_jump(zombie: DolphinRiderZombie, position_comp: Position3DComponent) -> void:
	_finish_jump(zombie, position_comp, position_comp.position_3d.x + zombie.direction * jump_distance)

func _finish_blocked_jump(zombie: DolphinRiderZombie, position_comp: Position3DComponent) -> void:
	Global.audio_manager.play_sfx(&"bonk")
	var board := (get_parent() as Entity).context as Board
	var effect := Global.entity_registry.create(&"tallnut_block", &"classic") as Node2D
	board.add_effect(effect, _jump_block_effect_position)
	_finish_jump(zombie, position_comp, _jump_block_x)

func _finish_jump(zombie: DolphinRiderZombie, position_comp: Position3DComponent, landing_x: float) -> void:
	zombie.animation_state = DolphinRiderZombie.AnimationState.Swim
	var playback := zombie.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Swim", true)
	zombie.body.position = Vector2.ZERO
	position_comp.position_3d.x = landing_x
	zombie.remove_tag(&"off_ground")
	phase = Phase.Swimming
	_jump_blocked = false
	_exit_depth = 0.0
	_sync_height(position_comp)
	_sync_attack_phase()
	speed = _sample_speed(slow_speed_range)
	_set_attack_enabled(true)

func _leave_pool_with_dolphin(zombie: DolphinRiderZombie, position_comp: Position3DComponent) -> void:
	phase = Phase.WalkingDolphin
	zombie.animation_state = DolphinRiderZombie.AnimationState.WalkDolphin
	# 身体先位于低处，再逐帧升回陆地高度
	_exit_depth = pool_exit_depth
	zombie.body.position = Vector2.ZERO
	_sync_height(position_comp)
	zombie.shadow.show()
	zombie.clear_water_clip()
	_spawn_pool_splash()
	Global.audio_manager.play_sfx(&"plant_water")
	speed = _sample_speed(speed_range)

func _leave_pool(zombie: DolphinRiderZombie, position_comp: Position3DComponent) -> void:
	phase = Phase.WalkingWithoutDolphin
	zombie.animation_state = DolphinRiderZombie.AnimationState.Walk
	_exit_depth = pool_exit_depth
	zombie.body.position = Vector2.ZERO
	_sync_height(position_comp)
	zombie.shadow.show()
	zombie.clear_water_clip()
	_spawn_pool_splash()
	Global.audio_manager.play_sfx(&"plant_water")
	speed = _sample_speed(speed_range)
	# 不会在失去海豚后的左侧短陆地区域重新开始啃咬
	_set_attack_enabled(false)

func _detect_jump_target(position_comp: Position3DComponent, zombie: DolphinRiderZombie) -> Plant:
	var board := (get_parent() as Entity).context as Board
	if zombie.has_tag(&"headless"):
		return null
	var origin := jump_query_box.to_world(position_comp.position_3d, zombie.get_mirror_sign() < 0.0).get_center()
	for geometry_comp in board.intersect(_query_shape, origin):
		var plant := geometry_comp.get_parent() as Plant
		if plant == null or plant.has_tag(&"airborne") or plant.has_tag(&"untargetable") \
				or not GameplayQuery.is_alive(plant):
			continue
		if not _has_required_horizontal_overlap(geometry_comp, origin):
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
	var query_half_width := jump_query_box.get_half_extents().x
	var overlap := minf(
		query_origin.x + query_half_width,
		target_center_x + target_half_width,
	) - maxf(
		query_origin.x - query_half_width,
		target_center_x - target_half_width,
	)
	return overlap + 0.00001 >= _REQUIRED_PLANT_OVERLAP_X

func _process_root_motion(position_comp: Position3DComponent, zombie: DolphinRiderZombie) -> void:
	var board := (get_parent() as Entity).context as Board
	if not zombie.animation_tree.active or zombie.is_attacking:
		return
	var offset: float = zombie.sample_ground_motion([&"WalkDolphin", &"Swim", &"Walk"], zombie.ground_node)
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(offset)
	_sync_height(position_comp)
	position_comp.calc_position_2d()

func _move_direct(position_comp: Position3DComponent, zombie: Zombie, direct_speed: float, delta: float) -> void:
	position_comp.position_3d.x += zombie.direction * direct_speed * delta
	_sync_height(position_comp)
	position_comp.calc_position_2d()

func _update_exit_height(delta: float) -> void:
	if _exit_depth <= 0.0:
		return
	_exit_depth = move_toward(_exit_depth, 0.0, pool_exit_rise_speed * delta)

func _update_row_change(delta: float, position_comp: Position3DComponent) -> void:
	if not is_changing_row():
		return
	_advance_row_change(delta, position_comp)
	_sync_height(position_comp)
	position_comp.calc_position_2d()

# 骑乘动画以水面为基准；失去海豚后的 50px 下沉、出水回升统一写入世界高度。
func _sync_height(position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	if phase == Phase.Jumping or _ladder_phase != LadderPhase.None:
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	match phase:
		Phase.Swimming:
			position_comp.position_3d.z = surface - pool_sink_depth
		Phase.Riding, Phase.EnteringPool:
			position_comp.position_3d.z = surface
		_:
			position_comp.position_3d.z = board.get_ground_z(position_comp.position_3d) - _exit_depth
	position_comp.shadow_surface_z = surface
	position_comp.calc_position_2d()

func _apply_pool_clip(zombie: DolphinRiderZombie, position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	# 攀梯时身体已离开水面，落地后再恢复本阶段的裁剪。
	if _ladder_phase != LadderPhase.None:
		geometry_comp.clear_clip()
		zombie.set_water_visual(NAN)
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var clip_offset := NAN
	match phase:
		Phase.EnteringPool:
			var progress := _state_progress(zombie, &"JumpInPool")
			if progress >= 0.56 and progress <= 0.65:
				clip_offset = -10.0 * zombie.visual_scale
			elif progress >= 0.75:
				clip_offset = 0.0
		Phase.Riding:
			clip_offset = 0.0
		Phase.Jumping:
			var progress := _state_progress(zombie, &"DolphinJump")
			if progress <= 0.06:
				clip_offset = 0.0
			elif progress >= 0.5 and progress <= 0.76:
				clip_offset = 3.0 * zombie.visual_scale - (position_comp.position_3d.z - surface) * 80.0
		Phase.WalkingDolphin, Phase.WalkingWithoutDolphin:
			if _exit_depth > 0.0:
				clip_offset = -10.0 * zombie.visual_scale
	if zombie.has_tag(&"tangle_kelp_target"):
		if phase == Phase.Riding:
			clip_offset = 5.0 * zombie.visual_scale
		elif phase == Phase.Swimming:
			clip_offset = 4.0 * zombie.visual_scale
	# 游泳动画自身只显示水面以上的身体，几何仍按水面裁掉水下部分。
	if not is_nan(clip_offset) or phase == Phase.Swimming:
		geometry_comp.clip_bottom(surface - position_comp.position_3d.z)
	else:
		geometry_comp.clear_clip()
	if is_nan(clip_offset):
		zombie.set_water_visual(NAN)
	else:
		var point := Vector3(position_comp.position_3d.x, position_comp.position_3d.y, surface)
		zombie.set_water_visual(board.coord_3d_to_2d(point).y + zombie.get_water_clip_offset_y() + clip_offset)
	zombie.shadow.visible = phase in [Phase.WalkingDolphin, Phase.WalkingWithoutDolphin] and _exit_depth <= 0.0

func _apply_death_visual(zombie: DolphinRiderZombie) -> void:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if not board.is_in_water(position_comp.position_3d):
		return
	zombie.body.position = Vector2.ZERO
	var surface := board.get_water_surface_z(position_comp.position_3d)
	position_comp.position_3d.z = surface - pool_sink_depth
	position_comp.calc_position_2d()
	var point := Vector3(position_comp.position_3d.x, position_comp.position_3d.y, surface)
	zombie.set_water_visual(board.coord_3d_to_2d(point).y + zombie.get_water_clip_offset_y() - 4.0 * zombie.visual_scale)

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

func _state_progress(zombie: DolphinRiderZombie, state: StringName) -> float:
	var playback := zombie.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if playback.get_current_node() != state:
		return 0.0
	var state_length := playback.get_current_length()
	return clampf(playback.get_current_play_position() / state_length, 0.0, 1.0) if state_length > 0.0 else 0.0

func _set_attack_enabled(value: bool) -> void:
	var attack_comp := Component.require_comp(get_parent(), DolphinRiderAttackComponent) as DolphinRiderAttackComponent
	attack_comp.set_blocked(&"dolphin_phase", not value)

func _sync_attack_phase() -> void:
	var attack_comp := Component.require_comp(get_parent(), DolphinRiderAttackComponent) as DolphinRiderAttackComponent
	attack_comp.set_dolphin_present(phase not in [Phase.Swimming, Phase.WalkingWithoutDolphin])

func _create_query_shape() -> void:
	_query_shape = BoxShape3D.new()
	_query_shape.size = jump_query_box.bounds.size

func _get_jump_gizmo_center() -> Vector3:
	var zombie := get_parent() as DolphinRiderZombie
	var position := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
	return jump_query_box.to_world(position, zombie.get_mirror_sign() < 0.0).get_center()

func _get_jump_gizmo_half_extents() -> Vector3:
	return jump_query_box.get_half_extents() if phase == Phase.Riding else Vector3.ZERO

func _on_jump_in_pool_splash() -> void:
	if phase != Phase.EnteringPool or _entry_splash_played:
		return
	_entry_splash_played = true
	_spawn_pool_splash(Vector2(1.2, 0.8))
	Global.audio_manager.play_sfx(&"zombie_entering_water")

func _on_dolphin_jump_splash() -> void:
	if phase != Phase.Jumping or _jump_splash_played:
		return
	_jump_splash_played = true
	_spawn_pool_splash(Vector2(1.2, 0.8))
	Global.audio_manager.play_sfx(&"zombie_entering_water")

func _on_dolphin_jump_end() -> void:
	var zombie := get_parent() as DolphinRiderZombie
	if phase != Phase.Jumping or _jump_blocked:
		return
	_finish_dolphin_jump(zombie,
		Component.require_comp(zombie, Position3DComponent) as Position3DComponent)
