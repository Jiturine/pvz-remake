class_name NewspaperZombieMovementComponent extends ZombieGroundMovementComponent
## 读报僵尸的移动组件

## 普通游泳时根节点相对水面的下沉深度（像素）。
var pool_sink_depth_px := 40.0

var _water_active := false

func _ready() -> void:
	var zombie := get_parent() as NewspaperZombie
	if not zombie.is_restoring:
		zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as NewspaperZombie
	if zombie.animation_state == NewspaperZombie.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = NewspaperZombie.AnimationState.Walk

func _process(delta: float) -> void:
	var zombie := get_parent() as NewspaperZombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	_process_ground_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	speed_range = Vector2(0.23, 0.37) * 47.0 / 80.0
	super.initialize(data)
	pool_sink_depth_px = data.get("pool_sink_depth_px", pool_sink_depth_px)

func save() -> Dictionary:
	var data := super.save()
	data["pool_sink_depth_px"] = pool_sink_depth_px
	data["water_active"] = _water_active
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	pool_sink_depth_px = data.get("pool_sink_depth_px", pool_sink_depth_px)
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_animation_speed()
		_update_water(0.0)
	)

## 结束啃咬等表现后，恢复当前读报或无报纸的行走动画。
func resume_movement_animation() -> void:
	var zombie := get_parent() as NewspaperZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	zombie.start_walk()

# 两种行走动画各自按根位移归一化，避免无报纸动画的步幅改变实际速度。
func _update_animation_speed() -> void:
	var character := get_parent() as Character
	for animation in [&"Walk", &"WalkNoPaper"]:
		var base_speed := _get_animation_ground_speed(animation)
		if base_speed > 0.0:
			character.animation_tree.set("parameters/StateMachine/%s/TimeScale/scale" % animation,
				speed / base_speed / root_motion_animation_scale)

## 消费行走动画根位移，并推进换行、攀梯与横向位置。
func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NewspaperZombie
	if not zombie.animation_tree.active:
		return
	_update_row_change(delta)
	if zombie.is_attacking:
		return
	var ground_offset_2d: float = zombie.sample_ground_motion([&"Walk", &"WalkNoPaper"], zombie.ground_node)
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

# 此类型的入出水过渡独立保存在移动组件中，不依赖公共移动父类。
func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NewspaperZombie
	# 运行条件由 _process 统一检查；读档仍可用 delta=0 重建裁剪。
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if not board:
		return
	var in_water := board.is_in_water(position_comp.position_3d)
	# 只在运行时首次入水触发；读档的零步长裁剪重建不重放表现。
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
