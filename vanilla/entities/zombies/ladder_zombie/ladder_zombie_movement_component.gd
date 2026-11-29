class_name LadderZombieMovementComponent extends ZombieGroundMovementComponent
## 扶梯僵尸的移动组件

var _water_active := false

func _init() -> void:
	speed_range = Vector2(0.79, 0.81) * 47.0 / 80.0

func _ready() -> void:
	var zombie := get_parent() as LadderZombie
	if not zombie.is_restoring:
		zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as LadderZombie
	if zombie.animation_state == LadderZombie.AnimationState.Idle:
		(Component.require_comp(zombie, LadderZombieComponent) as LadderZombieComponent).resume_movement_animation()

func _process(delta: float) -> void:
	var zombie := get_parent() as LadderZombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	_process_ground_movement(delta)
	_update_water(delta)

func save() -> Dictionary:
	var data := super.save()
	data["water_active"] = _water_active
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void: _update_water(0.0))

# 两种行走动画分别按自己的平均根位移计算倍率
func _update_animation_speed() -> void:
	var zombie := get_parent() as LadderZombie
	for animation in [&"LadderWalk", &"Walk"]:
		var base_speed := _get_animation_ground_speed(animation)
		if base_speed > 0.0:
			zombie.animation_tree.set("parameters/StateMachine/%s/TimeScale/scale" % animation, speed / base_speed / root_motion_animation_scale)

func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as LadderZombie
	if not zombie.animation_tree.active:
		return
	if (Component.require_comp(zombie, LadderZombieComponent) as LadderZombieComponent).phase == LadderZombieComponent.Phase.Placing:
		return
	_update_row_change(delta)
	if zombie.is_attacking:
		return
	var ground_offset_2d: float = zombie.sample_ground_motion([&"LadderWalk", &"Walk"], zombie.ground_node)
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

func _update_row_change(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not is_changing_row():
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	_advance_row_change(delta, position_comp)
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()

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
