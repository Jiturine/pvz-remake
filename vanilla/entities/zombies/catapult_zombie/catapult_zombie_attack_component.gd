class_name CatapultZombieAttackComponent extends AttackComponent
## 投石车僵尸的索敌、投篮、剩余弹药和装填，并在攻击期间暂停行进

## 可开始投篮的最右横向位置（格），以棋盘左边缘为零
var shoot_max_x := 650.0 / 80.0

## 投篮目标与车辆的最小横向距离（格）
var min_target_distance := 100.0 / 80.0

## 一次投篮动画结束后的装填间隔（秒）
var reload_time := 3.0

## 剩余篮球数量。
var ammo := 20
var reload_left := 0.0

func _ready() -> void:
	var zombie := get_parent() as CatapultZombie
	zombie.animation_shoot.connect(_fire)
	zombie.animation_shoot_end.connect(_shot_end)
	zombie.show_ammo(ammo)
	_sync_movement_blocked()

func _process(delta: float) -> void:
	var zombie := get_parent() as CatapultZombie
	if not enabled or not GameplayQuery.is_alive(zombie):
		return
	if zombie.animation_state == CatapultZombie.AnimationState.Shoot:
		return
	if reload_left > 0.0:
		reload_left = maxf(reload_left - delta, 0.0)
		if reload_left > 0.0:
			return
	if ammo <= 0 or not _try_shoot():
		zombie.start_walk()
	_sync_movement_blocked()

func initialize(data: Dictionary) -> void:
	attack_damage = 75
	super.initialize(data)
	shoot_max_x = data.get("shoot_max_x", shoot_max_x)
	min_target_distance = data.get("min_target_distance", min_target_distance)
	reload_time = data.get("reload_time", reload_time)
	ammo = data.get("ammo", ammo)

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"shoot_max_x": shoot_max_x,
		"min_target_distance": min_target_distance,
		"reload_time": reload_time,
		"ammo": ammo,
		"reload_left": reload_left,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	shoot_max_x = data["shoot_max_x"]
	min_target_distance = data["min_target_distance"]
	reload_time = data["reload_time"]
	ammo = data["ammo"]
	reload_left = data["reload_left"]

## 投篮和装填期间的移动阻塞由攻击组件自己维护
func _sync_movement_blocked() -> void:
	var zombie := get_parent() as CatapultZombie
	var movement_comp := Component.require_comp(zombie, CatapultZombieMovementComponent) as CatapultZombieMovementComponent
	movement_comp.set_blocked(&"catapult_attack", zombie.animation_state == CatapultZombie.AnimationState.Shoot or reload_left > 0.0)

func _try_shoot() -> bool:
	var zombie := get_parent() as CatapultZombie
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if position_comp.position_3d.x > shoot_max_x:
		zombie.start_walk()
		return false
	if _find_target() == null:
		zombie.start_walk()
		return false
	zombie.start_shooting()
	return true

func _find_target() -> Plant:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var row := board.get_nearest_row(position_comp.position_3d)
	var shape := BoxShape3D.new()
	shape.size = Vector3(100.0, 1.0, 200.0)
	var best: Plant
	var best_priority := INF
	for geometry_comp in board.intersect(shape, position_comp.position_3d - Vector3(50.0, 0.0, 0.0)):
		var plant := geometry_comp.get_parent() as Plant
		if plant == null or not GameplayQuery.is_alive(plant) or plant.has_tag(&"spiky"):
			continue
		var coord: Variant = board.find_plant_grid_coord(plant)
		if coord == null or coord.y != row \
				or position_comp.position_3d.x < board.coord_grid_to_3d(coord.x, row).x + min_target_distance:
			continue
		# 保留原先最左列优先、同格主体先于南瓜的选择顺序。
		var slot_priority := 0 if board.get_plant(coord, &"main") == plant else 1
		if slot_priority == 1 and board.get_plant(coord, &"shell") != plant:
			continue
		var priority: int = coord.x * 2 + slot_priority
		if priority < best_priority:
			best = plant
			best_priority = priority
	return best

func _fire() -> void:
	var zombie := get_parent() as CatapultZombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.animation_state != CatapultZombie.AnimationState.Shoot \
			or zombie.get_current_animation_info().delta <= 0.0:
		return
	var target := _find_target()
	if ammo <= 0 or target == null:
		return
	var board := (get_parent() as Entity).context as Board
	var ball := Global.entity_registry.create(&"basketball", &"classic") as Basketball
	ball.faction = zombie.faction
	ball.damage = attack_damage
	var ball_position_comp := Component.require_comp(ball, Position3DComponent) as Position3DComponent
	var zombie_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var marker_offset := zombie.basketball_spawn_marker.global_position - zombie.global_position
	var origin := zombie_position_comp.position_3d + board.coord_2d_to_3d_in_xoz(marker_offset)
	var geometry_comp := Component.require_comp(target, BoxGeometryComponent) as BoxGeometryComponent
	var landing := geometry_comp.get_center_3d() + Vector3(0.0, 0.0, geometry_comp.half_extents.z)
	ball_position_comp.shadow_surface_z = board.get_ground_z(origin)
	ball.launch(origin, landing, board.find_plant_grid_coord(target))
	board.add_entity(ball)
	ball_position_comp.calc_position_2d()
	Global.audio_manager.play_sfx(&"basketball")

func _shot_end() -> void:
	var zombie := get_parent() as CatapultZombie
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.animation_state != CatapultZombie.AnimationState.Shoot \
			or zombie.get_current_animation_info().delta <= 0.0:
		return
	ammo = maxi(ammo - 1, 0)
	(get_parent() as CatapultZombie).show_ammo(ammo)
	reload_left = reload_time if ammo > 0 else 0.0
	if ammo > 0:
		zombie.start_idle()
	else:
		zombie.start_walk()
	_sync_movement_blocked()
