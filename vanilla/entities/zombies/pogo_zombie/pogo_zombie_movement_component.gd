class_name PogoZombieMovementComponent extends ZombieGroundMovementComponent
## 管理弹跳越障、失杆落地，以及地面的根位移、攀梯、换行和水面过渡。

# 原版动画绘制额外右移 15px，再加素材原点到本项目脚底中心的偏移。
const SOURCE_ROOT_OFFSET_X := 15.0 + 55.5182
const VAULT_LANDING_OFFSET := (60.0 + 40.0 - SOURCE_ROOT_OFFSET_X) / 80.0

## 普通弹跳的最大抬升高度（格）
var bounce_altitude := 40.0 / 80.0

## 弹跳时的前进速度
var bounce_speed := 0.45 * 100.0 / 80.0

var _bounce_height := 40.0 / 80.0
var _vault_target_x := NAN
var _preparing_vault := false

var _water_active := false

# 越障仅比较横向重叠与所在行，查询高度不随弹跳升降。
var _vault_query_shape := BoxShape3D.new()

func _init() -> void:
	speed_range = Vector2.ONE * 0.45 * 47.0 / 80.0

func _ready() -> void:
	var entry_zombie := get_parent() as PogoZombie
	if not entry_zombie.is_restoring:
		entry_zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	(get_parent() as PogoZombie).pogo_animation_start.connect(_on_pogo_cycle)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as PogoZombie
	if zombie.animation_state == PogoZombie.AnimationState.Idle:
		zombie.start_pogo()

func _process(delta: float) -> void:
	if not enabled or not GameplayQuery.is_alive(get_parent() as PogoZombie):
		return
	_process_pogo()
	_process_ground_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	bounce_altitude = data.get("bounce_altitude", bounce_altitude)
	bounce_speed = data.get("bounce_speed", bounce_speed)
	_bounce_height = bounce_altitude

func save() -> Dictionary:
	var data := super.save()
	data["bounce_altitude"] = bounce_altitude
	data["bounce_speed"] = bounce_speed
	data["water_active"] = _water_active
	data.merge({"bounce_height": _bounce_height, "vault_target_x": _vault_target_x, "preparing_vault": _preparing_vault})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	bounce_altitude = data["bounce_altitude"]
	bounce_speed = data["bounce_speed"]
	_bounce_height = data.get("bounce_height", bounce_altitude)
	_vault_target_x = data.get("vault_target_x", NAN)
	_preparing_vault = data.get("preparing_vault", false)
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void: _update_water(0.0))

func break_pogo() -> void:
	var zombie := get_parent() as PogoZombie
	if not zombie.has_pogo:
		return
	zombie.break_pogo()
	_vault_target_x = NAN
	_preparing_vault = false
	_bounce_height = bounce_altitude
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.snap_to_ground()

# 持杆时不索敌啃咬；失杆后才能交给普通攻击流程
func can_attack_target(_target: Character) -> bool:
	var zombie := get_parent() as PogoZombie
	return not zombie.has_pogo and zombie.animation_state in [PogoZombie.AnimationState.Walk, PogoZombie.AnimationState.Eat]

func resume_movement_animation() -> void:
	var zombie := get_parent() as PogoZombie
	if not GameplayQuery.is_alive(zombie):
		return
	if zombie.has_pogo:
		zombie.start_pogo()
	else:
		zombie.start_walk()

func _update_animation_speed() -> void:
	var character := get_parent() as Character
	var base_speed := _get_animation_ground_speed(&"Walk")
	if base_speed <= 0.0:
		return
	var time_scale := speed / base_speed / root_motion_animation_scale
	character.animation_tree.set(&"parameters/StateMachine/Walk/TimeScale/scale", time_scale)

func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as PogoZombie
	if zombie.has_pogo:
		return
	_update_row_change(delta)
	if not zombie.animation_tree.active or zombie.animation_state != PogoZombie.AnimationState.Walk:
		return
	var ground_offset_2d: float = zombie.sample_ground_motion([&"Walk"], zombie.ground_node)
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
	if (zombie as PogoZombie).has_pogo:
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

# 从 Pogo 叶动画读取时钟，局部倍率、寒冷和读档进度自然保持同步。
func _process_pogo() -> void:
	var zombie := get_parent() as PogoZombie
	if not zombie.has_pogo or zombie.animation_state != PogoZombie.AnimationState.Pogo:
		return
	var info := zombie.get_current_animation_info()
	if info.anim_name != &"Pogo":
		return
	var duration := zombie.animation_player.get_animation(&"Pogo").length
	var elapsed: float = info.pos
	# TimeSeek 的 current_delta 可能为负；恢复姿态不应反向推进水平位移。
	var delta := maxf(info.delta, 0.0)
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var ground := board.get_water_surface_z(position_comp.position_3d) if board.is_in_water(position_comp.position_3d) else board.get_ground_z(position_comp.position_3d)
	var current_speed := bounce_speed
	if _preparing_vault:
		current_speed = 0.0
	elif not is_nan(_vault_target_x):
		current_speed = absf(position_comp.position_3d.x - _vault_target_x) / maxf(duration - elapsed, 0.01)
	if is_nan(_vault_target_x):
		position_comp.position_3d.x += current_speed * delta * zombie.direction
	else:
		position_comp.position_3d.x = move_toward(position_comp.position_3d.x, _vault_target_x, current_speed * delta)
	position_comp.position_3d.z = ground + 9.0 / 80.0 + sin(PI * elapsed / duration) * _bounce_height
	position_comp.shadow_surface_z = ground
	position_comp.calc_position_2d()

func _on_pogo_cycle() -> void:
	var zombie := get_parent() as PogoZombie
	if zombie.get_current_animation_info().delta <= 0.0:
		return
	if not zombie.has_pogo or zombie.animation_state != PogoZombie.AnimationState.Pogo or not GameplayQuery.is_alive(zombie):
		return
	Global.audio_manager.play_sfx(&"pogo_zombie")
	if not is_nan(_vault_target_x):
		_vault_target_x = NAN
		_bounce_height = bounce_altitude
		# 落地当轮继续检测下一株，避免多跳一轮后越过紧邻植物。
	if _preparing_vault:
		_preparing_vault = false
		var target := _find_vault_target(zombie)
		if target:
			var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
			_vault_target_x = target_position_comp.position_3d.x + zombie.direction * VAULT_LANDING_OFFSET
			_bounce_height = 90.0 / 80.0
		return
	var target := _find_vault_target(zombie)
	if target == null:
		_bounce_height = bounce_altitude
		return
	if target.entity_id == &"tallnut":
		Global.audio_manager.play_sfx(&"bonk")
		break_pogo()
		return
	_preparing_vault = true
	_bounce_height = 50.0 / 80.0

func _find_vault_target(zombie: PogoZombie) -> Plant:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var best: Plant
	var best_distance := INF
	# 原版越障攻击矩形为 (10, 0, 30, 115)，横向需与植物重叠至少 20px。
	var attack_x1 := position_comp.position_3d.x + zombie.direction * (SOURCE_ROOT_OFFSET_X - 40.0) / 80.0
	var attack_x2 := position_comp.position_3d.x + zombie.direction * (SOURCE_ROOT_OFFSET_X - 10.0) / 80.0
	_vault_query_shape.size = Vector3(absf(attack_x2 - attack_x1), 0.9, 200.0)
	var query_center := Vector3((attack_x1 + attack_x2) * 0.5, position_comp.position_3d.y, 0.0)
	for hit_geometry in board.intersect(_vault_query_shape, query_center):
		var plant := hit_geometry.get_parent() as Plant
		if plant == null or plant.faction == zombie.faction or not GameplayQuery.is_alive(plant) or plant.has_tag(&"untargetable"):
			continue
		var plant_position_comp := Component.get_comp(plant, Position3DComponent) as Position3DComponent
		if plant_position_comp == null or absf(plant_position_comp.position_3d.y - position_comp.position_3d.y) > 0.45:
			continue
		var geometry := Component.get_comp(plant, BoxGeometryComponent) as BoxGeometryComponent
		if geometry == null:
			continue
		var plant_center := geometry.get_center_3d().x
		var overlap := minf(maxf(attack_x1, attack_x2), plant_center + geometry.half_extents.x) \
			- maxf(minf(attack_x1, attack_x2), plant_center - geometry.half_extents.x)
		if overlap + 0.00001 < 20.0 / 80.0:
			continue
		var distance := (plant_position_comp.position_3d.x - position_comp.position_3d.x) * zombie.direction
		if distance >= 0.0 and (distance < best_distance \
				or (distance == best_distance and best != null and plant.get_index() < best.get_index())):
			best = plant
			best_distance = distance
	return best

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
