class_name DancerMovementComponent extends ZombieGroundMovementComponent
## 舞王与伴舞共用的移动组件

## 普通游泳时根节点相对水面的下沉深度（像素）。
var pool_sink_depth_px := 40.0

var _water_active := false

func _ready() -> void:
	var zombie := get_parent() as Zombie
	if not zombie.is_restoring:
		zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as Zombie
	if zombie is DancingZombie and zombie.animation_state == DancingZombie.AnimationState.Idle:
		zombie.show_moonwalk()
	elif zombie is BackupDancer and zombie.animation_state == BackupDancer.AnimationState.Idle:
		zombie.start_walk()

func _process(delta: float) -> void:
	var zombie := get_parent() as Zombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	_process_ground_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	speed_range = Vector2.ONE * 0.45 * 47.0 / 80.0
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

## 结束啃咬等表现后，恢复当前舞步阶段的动画。
func resume_movement_animation() -> void:
	var zombie := get_parent() as Zombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	zombie.start_walk()

## 按参考动画平均根位移速度和视觉缩放，同步行走动画倍率。
func _update_animation_speed() -> void:
	var character := get_parent() as Character
	var base_speed := _get_animation_ground_speed(&"Walk")
	if base_speed <= 0.0:
		return
	var time_scale := speed / base_speed / root_motion_animation_scale
	character.animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", time_scale)

func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	_update_row_change(delta)
	var dancer := get_parent() as Zombie
	var formation_comp := Component.require_comp(dancer, DancerFormationComponent) as DancerFormationComponent
	if formation_comp.is_group_blocked() or not dancer.animation_tree.active:
		return
	var info: Dictionary = dancer.get_current_animation_info()
	var animation_name: StringName = info.get("anim_name", &"")
	if animation_name != &"Walk" and animation_name != &"Moonwalk":
		return
	# 舞步会反复翻转 Body；这里只取原始动画的局部位移，方向仍由舞步规则决定
	var offset := dancer.sample_ground_motion([&"Walk", &"Moonwalk"], dancer.ground_node, true)
	if animation_name == &"Moonwalk":
		offset = -offset
	var position_comp := Component.require_comp(dancer, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x += board.coord_2d_x_to_3d_x(offset) * dancer.direction
	if _ladder_phase == LadderPhase.None:
		if not _water_active and not board.is_in_water(position_comp.position_3d):
			position_comp.snap_to_ground()
	else:
		_update_ladder_motion(delta, position_comp, dancer.direction)
	position_comp.calc_position_2d()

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
	# 运行条件由 _process 统一检查；读档仍可用 delta=0 重建裁剪。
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

## 在当前水面位置生成涟漪、水花和水滴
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
