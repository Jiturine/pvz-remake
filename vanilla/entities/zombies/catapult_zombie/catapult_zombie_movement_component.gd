class_name CatapultZombieMovementComponent extends MovementComponent
## 投石车僵尸的移动组件

var speed := -1.0

## 车辆碾压范围
## 原版动画原点为 mPosX - 10，BodyCorrect.x 为 -75.049774。
var crush_box := BoxRange3D.from_axis_ranges(
	(10.0 - 65.049774) / 80.0, (143.0 - 65.049774) / 80.0,
	-0.3, 0.3, 0.0, 1.75,
):
	set(value):
		crush_box = value
		if _crush_shape != null:
			_crush_shape.size = crush_box.bounds.size

var _water_active := false
var _crush_shape: BoxShape3D
var _crush_gizmo_id := -1

func _ready() -> void:
	var entry_zombie := get_parent() as CatapultZombie
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	if speed < 0.0:
		speed = randf_range(0.23, 0.37) * 100.0 / 80.0
	_crush_shape = BoxShape3D.new()
	_crush_shape.size = crush_box.bounds.size

func _start_entry_animation() -> void:
	var zombie := get_parent() as CatapultZombie
	if zombie.animation_state == CatapultZombie.AnimationState.Idle:
		zombie.start_walk()

func _process(delta: float) -> void:
	if not enabled or not GameplayQuery.is_alive(get_parent() as CatapultZombie):
		return
	_move_and_crush(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	speed = data.get("speed", speed)
	crush_box = data.get("crush_box", crush_box)

func save() -> Dictionary:
	var data := {
		"speed": speed,
		"crush_center": crush_box.get_center(),
		"crush_half_extents": crush_box.get_half_extents(),
		"water_active": _water_active,
	}
	return data

func restore(data: Dictionary) -> void:
	speed = data["speed"]
	crush_box = BoxRange3D.from_center_half_extents(data["crush_center"], data["crush_half_extents"])
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void:
		_update_water(0.0)
	)

func enter_context(_context: Node) -> void:
	if _crush_gizmo_id == -1:
		_crush_gizmo_id = Global.gizmo_manager.add_box(
			get_parent(), _crush_center, func(): return crush_box.get_half_extents(),
			func(): return Color.ORANGE, &"attack")

func exit_context() -> void:
	Global.gizmo_manager.remove(_crush_gizmo_id)
	_crush_gizmo_id = -1

func _crush_center() -> Vector3:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	return crush_box.to_world(position_comp.position_3d,
		(get_parent() as CatapultZombie).get_mirror_sign() < 0.0).get_center()


func _move_and_crush(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	position_comp.position_3d.x += speed * delta * (get_parent() as CatapultZombie).direction
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()
	position_comp.calc_position_2d()
	var hit_plants := {}
	var center := _crush_center()
	var half_width := crush_box.get_half_extents().x
	for geometry_comp in board.intersect(_crush_shape, center):
		var plant := geometry_comp.get_parent() as Plant
		if plant == null or hit_plants.has(plant) or plant.has_tag(&"spiky"):
			continue
		var plant_position := Component.require_comp(plant, Position3DComponent) as Position3DComponent
		if board.get_nearest_row(plant_position.position_3d) != board.get_nearest_row(position_comp.position_3d):
			continue
		if geometry_comp is BoxGeometryComponent:
			var plant_center: float = geometry_comp.get_center_3d().x
			var plant_half_width: float = geometry_comp.half_extents.x
			var overlap := minf(center.x + half_width, plant_center + plant_half_width) \
				- maxf(center.x - half_width, plant_center - plant_half_width)
			if overlap + 0.00001 < 20.0 / 80.0:
				continue
		hit_plants[plant] = true
		var health_comp := Component.get_comp(plant, HealthComponent) as HealthComponent
		if health_comp:
			health_comp.squish(get_parent())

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
