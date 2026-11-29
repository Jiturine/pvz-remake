class_name ZomboniMovementComponent extends MovementComponent
## 冰车僵尸的移动组件

## 实际行驶速度（格/秒）
var speed := 0.25 * 100.0 / 80.0

## 入水下沉高度（格）
var pool_sink_depth := 40.0 / 80.0

## 入水过渡时间（秒）
var pool_transition_time := 0.4

var _water_active := false
var _crush_gizmo_id := -1
var _crush_shape := BoxShape3D.new()

func _ready() -> void:
	var zombie := get_parent() as Zomboni
	if not zombie.is_restoring:
		zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)

func _start_entry_animation() -> void:
	var zombie := get_parent() as Zomboni
	if zombie.animation_state == Zomboni.AnimationState.Idle:
		zombie.is_idle = false
		zombie.animation_state = Zomboni.AnimationState.Drive

func _process(delta: float) -> void:
	_process_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	speed = data.get("speed", speed)
	pool_sink_depth = data.get("pool_sink_depth", pool_sink_depth)
	pool_transition_time = data.get("pool_transition_time", pool_transition_time)

func save() -> Dictionary:
	var data := super.save()
	data["speed"] = speed
	data["pool_sink_depth"] = pool_sink_depth
	data["pool_transition_time"] = pool_transition_time
	data["water_active"] = _water_active
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	speed = data.get("speed", speed)
	pool_sink_depth = data.get("pool_sink_depth", pool_sink_depth)
	pool_transition_time = data.get("pool_transition_time", pool_transition_time)
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_water(0.0)
	)

func enter_context(_context: Node) -> void:
	if _crush_gizmo_id == -1:
		_crush_gizmo_id = Global.gizmo_manager.add_box(
			get_parent(), _crush_center, func(): return _crush_box().get_half_extents(),
			func(): return Color.ORANGE, &"attack")
	var zomboni := get_parent() as Zomboni
	if zomboni.is_restoring or not GameplayQuery.is_alive(zomboni) or not enabled:
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	Global.audio_manager.play_sfx(&"zamboni")
	_update_ice_road(position_comp)

func exit_context() -> void:
	Global.gizmo_manager.remove(_crush_gizmo_id)
	_crush_gizmo_id = -1

func _process_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not enabled:
		return
	var zomboni := get_parent() as Zomboni
	if not GameplayQuery.is_alive(zomboni):
		return
	_update_speed()
	var position_comp := Component.require_comp(zomboni, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x -= speed * delta
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()
	_update_ice_road(position_comp)
	_crush_plants(position_comp)

func _update_speed() -> void:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	# 按逻辑横坐标插值行驶速度（格/秒）
	if position_comp.position_3d.x > 4.0:
		speed = clampf(
			remap(position_comp.position_3d.x, 7.75, 2.75, 0.3125, 0.0625), 0.0625, 0.3125,
		)

func _update_ice_road(position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var point := position_comp.position_3d
	# 比较车身左右各一像素处的地表高度；斜坡和水中不铺冰，也不续期
	var step := Vector3(1.0 / 80.0, 0.0, 0.0)
	if board.is_in_water(point) or not is_equal_approx(
			board.get_ground_z(point - step), board.get_ground_z(point + step)):
		return
	var zomboni := get_parent() as Zomboni
	var marker_offset := zomboni.ice_road_marker.global_position - zomboni.global_position
	var marker := board.coord_3d_to_2d(point) + marker_offset
	var ice_x := point.x + marker_offset.x / 80.0
	if ice_x < board.get_grid_right_boundary():
		board.refresh_ice_road(board.get_nearest_row(point), ice_x, marker.y)

func _crush_plants(position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var box := _crush_box()
	_crush_shape.size = box.bounds.size
	var hit_plants := {}
	var origin := box.to_world(position_comp.position_3d).get_center()
	for geometry_comp in board.intersect(_crush_shape, origin):
		var plant := geometry_comp.get_parent() as Plant
		if not plant or hit_plants.has(plant) or plant.has_tag(&"spiky"):
			continue
		var half_width := (geometry_comp.shape as BoxShape3D).size.x * 0.5 if geometry_comp.shape is BoxShape3D \
			else (geometry_comp.shape as SphereShape3D).radius
		var target_x: float = geometry_comp.get_center_3d().x
		var overlap := minf(origin.x + box.get_half_extents().x, target_x + half_width) \
			- maxf(origin.x - box.get_half_extents().x, target_x - half_width)
		if overlap + 0.00001 < 20.0 / 80.0:
			continue
		hit_plants[plant] = true
		var health_comp := Component.get_comp(plant, HealthComponent) as HealthComponent
		if health_comp:
			health_comp.squish(get_parent())

func _crush_center() -> Vector3:
	var zomboni := get_parent() as Zomboni
	var position_comp := Component.require_comp(zomboni, Position3DComponent) as Position3DComponent
	return _crush_box().to_world(position_comp.position_3d).get_center()

func _crush_box() -> BoxRange3D:
	return BoxRange3D.from_center_half_extents(
		(get_parent() as Zomboni).get_original_box_offset(),
		Vector3(133.0 / 160.0, 0.3, 140.0 / 160.0),
	)

func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as Zomboni
	
	if delta > 0.0 and (not enabled or not GameplayQuery.is_alive(zombie)):
		return
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var in_water := board.is_in_water(position_comp.position_3d)

	if delta > 0.0 and not zombie.is_restoring and in_water and not _water_active:
		_spawn_pool_splash()
		Global.audio_manager.play_sfx(&"zombie_splash")
	if not in_water and not _water_active:
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var depth := pool_sink_depth * zombie.visual_scale
	var target_z := surface - depth if in_water else board.get_ground_z(position_comp.position_3d)
	position_comp.position_3d.z = move_toward(position_comp.position_3d.z, target_z, depth / pool_transition_time * delta)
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
	var zombie := get_parent() as Zomboni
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
