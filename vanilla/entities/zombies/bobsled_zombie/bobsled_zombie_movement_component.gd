class_name BobsledZombieMovementComponent extends ZombieGroundMovementComponent
## 管理单个雪橇队员的步行、攀梯、换行和入出水；乘车位移交给雪橇控制器。

## 所属雪橇；成员下车后清空，不保留领队或其他成员的重复状态。
var sled: Bobsled:
	set(value):
		sled = value
		var attached := is_instance_valid(sled)
		if attached:
			var team_comp := Component.require_comp(sled, BobsledTeamComponent) as BobsledTeamComponent
			attached = team_comp.phase != BobsledTeamComponent.Phase.Crashing
		# 乘车时由雪橇统一投影，避免队员自动投影覆盖车壳前后层级。
		(Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).set_blocked(&"bobsled", attached)

var riding: bool:
	get:
		return is_instance_valid(sled) and not sled.is_queued_for_deletion()

var _water_active := false

func _ready() -> void:
	var entry_zombie := get_parent() as BobsledZombie
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as BobsledZombie
	if zombie.animation_state == BobsledZombie.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = BobsledZombie.AnimationState.Push if riding else BobsledZombie.AnimationState.Walk

func _process(delta: float) -> void:
	var zombie := get_parent() as BobsledZombie
	if not enabled or not GameplayQuery.is_alive(zombie):
		return
	if riding:
		var team_comp := Component.require_comp(sled, BobsledTeamComponent) as BobsledTeamComponent
		if team_comp.phase != BobsledTeamComponent.Phase.Crashing:
			return
	if not zombie.is_attacking:
		_process_ground_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	speed_range = Vector2(0.23, 0.37) * 47.0 / 80.0
	super.initialize(data)

func save() -> Dictionary:
	var data := super.save()
	data["water_active"] = _water_active
	data["sled_id"] = sled.ensure_persistent_id() if riding else 0
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	_water_active = data.get("water_active", false)
	add_post_restore(func(context: RestoreContext) -> void:
		sled = context.find_entity(data.get("sled_id", 0)) as Bobsled
		_update_water(0.0)
	)

func enter_context(_context: Node) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BobsledZombie
	if zombie.is_restoring or riding:
		return
	sled = Global.entity_registry.create(&"bobsled", &"classic") as Bobsled
	board.add_entity(sled)
	(Component.require_comp(sled, BobsledTeamComponent) as BobsledTeamComponent).form_team(zombie)

func exit_context() -> void:
	leave_sled()

## 仍在编组时，成员被直接移除会结束整队；已下车时不影响其他人。
func leave_sled() -> void:
	if not riding:
		sled = null
		return
	(Component.require_comp(sled, BobsledTeamComponent) as BobsledTeamComponent).remove_member(get_parent() as BobsledZombie)
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()

## 整队损坏退场结束前不开始啃咬。
func can_attack_target(_target: Character) -> bool:
	return not riding

func resume_movement_animation() -> void:
	if GameplayQuery.is_alive(get_parent() as BobsledZombie):
		(get_parent() as BobsledZombie).start_walk()

func _update_animation_speed() -> void:
	var base_speed := _get_animation_ground_speed(&"Walk")
	if base_speed > 0.0:
		(get_parent() as BobsledZombie).animation_tree.set(
			"parameters/StateMachine/Walk/TimeScale/scale", speed / base_speed / root_motion_animation_scale,
		)

func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BobsledZombie
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if is_changing_row():
		_advance_row_change(delta, position_comp)
	var offset := zombie.sample_ground_motion([&"Walk"], zombie.ground_node)
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(offset)
	if _ladder_phase != LadderPhase.None:
		_update_ladder_motion(delta, position_comp, zombie.direction)
	elif not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()
	position_comp.calc_position_2d()

func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BobsledZombie
	
	if delta > 0.0 and (not enabled or not GameplayQuery.is_alive(zombie)):
		return
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	if riding:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var in_water := board.is_in_water(position_comp.position_3d)
	# 只在运行时首次入水触发，生成入水效果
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
	var zombie := get_parent() as BobsledZombie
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
