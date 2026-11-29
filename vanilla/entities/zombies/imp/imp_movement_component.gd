class_name ImpMovementComponent extends ZombieGroundMovementComponent
## 小鬼僵尸的移动组件

var throw_speed := 3.0 * 100.0 / 80.0

var throw_gravity := 0.05 * 100.0 * 100.0 / 80.0

## 原版抛掷的起始离地高度（格）
var throw_height := 88.0 / 80.0

var _water_active := false
var _is_thrown := false
var _vertical_speed := 0.0

func _init() -> void:
	speed_range = Vector2(0.23, 0.37) * 47.0 / 80.0

func _ready() -> void:
	var entry_zombie := get_parent() as Imp
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	var imp := get_parent() as Imp
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()
	imp.land_animation_end.connect(_on_land_end)

func _start_entry_animation() -> void:
	var zombie := get_parent() as Imp
	if zombie.animation_state == Imp.AnimationState.Idle:
		zombie.start_walk()

func _process(delta: float) -> void:
	if not enabled or not GameplayQuery.is_alive(get_parent() as Imp):
		return
	_process_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	throw_speed = data.get("throw_speed", throw_speed)
	throw_gravity = data.get("throw_gravity", throw_gravity)
	throw_height = data.get("throw_height", throw_height)

func save() -> Dictionary:
	var data := super.save()
	data["throw_speed"] = throw_speed
	data["throw_gravity"] = throw_gravity
	data["throw_height"] = throw_height
	data["water_active"] = _water_active
	data.merge({"is_thrown": _is_thrown, "vertical_speed": _vertical_speed})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	throw_speed = data["throw_speed"]
	throw_gravity = data["throw_gravity"]
	throw_height = data["throw_height"]
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void: _update_water(0.0))
	_is_thrown = data.get("is_thrown", false)
	_vertical_speed = data.get("vertical_speed", 0.0)

## 从当前位置把小鬼抛向目标横坐标。
func throw_to(target_x: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var imp := get_parent() as Imp
	var position_comp := Component.require_comp(imp, Position3DComponent) as Position3DComponent
	# 屋顶允许负距离参数，使初始竖直速度向下，不能取绝对值。
	var distance := (target_x - position_comp.position_3d.x) * imp.direction
	_is_thrown = true
	position_comp.position_3d.z = board.get_ground_z(position_comp.position_3d) + throw_height
	_vertical_speed = 0.5 * (distance / throw_speed) * throw_gravity
	imp.start_thrown()
	imp.add_tag(&"off_ground")
	position_comp.shadow_surface_z = board.get_ground_z(position_comp.position_3d)
	position_comp.calc_position_2d()

## 飞行和落地阶段不参与索敌啃咬。
func can_attack_target(_target: Character) -> bool:
	return (get_parent() as Imp).animation_state in [Imp.AnimationState.Walk, Imp.AnimationState.Eat]

func resume_movement_animation() -> void:
	if GameplayQuery.is_alive(get_parent() as Imp) and can_attack_target(null):
		(get_parent() as Imp).start_walk()

func _on_land_end() -> void:
	var imp := get_parent() as Imp
	if imp.animation_state == Imp.AnimationState.Land and GameplayQuery.is_alive(imp):
		imp.start_walk()

func _update_animation_speed() -> void:
	var zombie := get_parent() as Imp
	var base_speed := _get_animation_ground_speed(&"Walk")
	if base_speed > 0.0:
		zombie.animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", speed / base_speed / root_motion_animation_scale)

func _process_movement(delta: float) -> void:
	if _is_thrown:
		_update_throw(delta)
	else:
		_update_walk(delta)

func _update_throw(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var imp := get_parent() as Imp
	var position_comp := Component.require_comp(imp, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x += imp.direction * throw_speed * delta
	_vertical_speed -= throw_gravity * delta
	position_comp.position_3d.z += _vertical_speed * delta
	var ground := board.get_ground_z(position_comp.position_3d)
	position_comp.shadow_surface_z = ground
	if position_comp.position_3d.z <= ground:
		position_comp.position_3d.z = ground
		_is_thrown = false
		imp.remove_tag(&"off_ground")
		imp.start_land()
	position_comp.calc_position_2d()

func _update_walk(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var imp := get_parent() as Imp
	if not enabled or imp.animation_state != Imp.AnimationState.Walk:
		return
	_update_row_change(delta)
	var offset: float = imp.sample_ground_motion([&"Walk"], imp.ground_node)
	var position_comp := Component.require_comp(imp, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(offset)
	if _ladder_phase != LadderPhase.None:
		_update_ladder_motion(delta, position_comp, imp.direction)
	elif not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()
	position_comp.calc_position_2d()

func _update_row_change(delta: float) -> void:
	if not is_changing_row():
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	_advance_row_change(delta, position_comp)

func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as Zombie
	
	if delta > 0.0 and (not enabled or not GameplayQuery.is_alive(zombie)):
		return
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	if _is_thrown:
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
