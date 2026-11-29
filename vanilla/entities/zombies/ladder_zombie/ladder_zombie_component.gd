class_name LadderZombieComponent extends Component
## 扶梯僵尸架梯功能组件

enum Phase {
	Carrying,
	Placing,
	Walking
}

## 失梯后的基础速度范围（格/秒）
var normal_speed_range := Vector2(0.23, 0.37) * 47.0 / 80.0

## 放梯目标的检测范围。
var query_box := BoxRange3D.from_center_half_extents(
	Vector3(-0.3, 0.0, 0.5), Vector3(0.3125, 0.15, 0.5),
):
	set(value):
		query_box = value
		if _query_shape != null:
			_query_shape.size = query_box.bounds.size

var phase := Phase.Carrying
var target_coord := Vector2i(-1, -1)

var _query_shape: BoxShape3D

func _ready() -> void:
	_query_shape = BoxShape3D.new()
	_query_shape.size = query_box.bounds.size
	(get_parent() as LadderZombie).place_ladder_animation_finished.connect(_finish_placing)

func _process(_delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as LadderZombie
	if not enabled or phase != Phase.Carrying or not GameplayQuery.is_alive(zombie) \
			or GameplayQuery.is_dying(zombie) or zombie.faction == Character.Faction.Plant:
		return
	var target := _find_ladder_target()
	if target:
		target_coord = board.find_plant_grid_coord(target)
		phase = Phase.Placing
		# 放梯接管动作，清除大蒜暂停，避免把放梯动画永久停住。
		(Component.require_comp(zombie, LadderZombieAttackComponent) as LadderZombieAttackComponent).finish_garlic_reaction()
		zombie.start_place_ladder()
		(Component.require_comp(zombie, LadderZombieMovementComponent) as LadderZombieMovementComponent).set_blocked(&"placing_ladder", true)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	normal_speed_range = data.get("normal_speed_range", normal_speed_range)
	query_box = data.get("query_box", query_box)

func save() -> Dictionary:
	return {
		"normal_speed_range": normal_speed_range,
		"query_center": query_box.get_center(),
		"query_half_extents": query_box.get_half_extents(),
		"target_coord": target_coord,
		"phase": phase,
	}

func restore(data: Dictionary) -> void:
	normal_speed_range = data["normal_speed_range"]
	query_box = BoxRange3D.from_center_half_extents(data["query_center"], data["query_half_extents"])
	phase = data["phase"]
	target_coord = data["target_coord"]
	add_post_restore(func(_context: RestoreContext) -> void:
		(Component.require_comp(get_parent(), LadderZombieMovementComponent) as LadderZombieMovementComponent).set_blocked(&"placing_ladder", phase == Phase.Placing)
	)

## 携梯时优先放梯跨过坚果或可搭梯植物，已有梯子则交给攀梯流程。
func can_attack_target(target: Character) -> bool:
	if phase == Phase.Placing:
		return false
	if phase != Phase.Carrying or not target is Plant or not _is_ladder_target(target as Plant):
		return true
	var board := (get_parent() as Entity).context as Board
	var coord: Variant = board.find_plant_grid_coord(target as Plant)
	return coord != null and board.get_ladder_at(coord) != null

func start_attack() -> void:
	if phase == Phase.Placing:
		return
	var zombie := get_parent() as LadderZombie
	zombie.start_attack(LadderZombie.AnimationState.LadderEat if phase == Phase.Carrying else LadderZombie.AnimationState.Eat)

func resume_movement_animation() -> void:
	var zombie := get_parent() as LadderZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed or phase == Phase.Placing:
		return
	zombie.start_walk(LadderZombie.AnimationState.LadderWalk if phase == Phase.Carrying else LadderZombie.AnimationState.Walk)

## 承伤、磁力吸取或放梯后，统一结束携梯与架梯阶段
func lose_ladder() -> void:
	if phase == Phase.Walking:
		return
	phase = Phase.Walking
	target_coord = Vector2i(-1, -1)
	var zombie := get_parent() as LadderZombie
	var movement_comp := Component.require_comp(zombie, LadderZombieMovementComponent) as LadderZombieMovementComponent
	movement_comp.set_blocked(&"placing_ladder", false)
	movement_comp.speed = randf_range(normal_speed_range.x, normal_speed_range.y)
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	if zombie.is_attacking:
		start_attack()
	elif not zombie.is_idle:
		resume_movement_animation()

# 只由放梯动画结束信号完成；目标消失时仍保留手中梯子
func _finish_placing() -> void:
	var zombie := get_parent() as LadderZombie
	if phase != Phase.Placing or not GameplayQuery.is_alive(zombie) or GameplayQuery.is_dying(zombie):
		return
	var board := (get_parent() as Entity).context as Board
	var target := _target_at_saved_coord()
	if target == null:
		phase = Phase.Carrying
		target_coord = Vector2i(-1, -1)
		(Component.require_comp(zombie, LadderZombieMovementComponent) as LadderZombieMovementComponent).set_blocked(&"placing_ladder", false)
		resume_movement_animation()
		return
	var ladder := Global.entity_registry.create(&"placed_ladder", &"classic") as Ladder
	ladder.grid_coord = target_coord
	var position_comp := Component.require_comp(ladder, Position3DComponent) as Position3DComponent
	position_comp.position_3d = board.coord_grid_to_3d(target_coord.x, target_coord.y)
	position_comp.shadow_surface_z = board.get_ground_z(position_comp.position_3d)
	board.add_entity(ladder)
	Global.audio_manager.play_sfx(&"ladder_zombie")
	(Component.require_comp(zombie, LadderShieldComponent) as LadderShieldComponent).remove_armor(false)

func _find_ladder_target() -> Plant:
	var zombie := get_parent() as LadderZombie
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var origin := query_box.to_world(position_comp.position_3d, zombie.get_mirror_sign() < 0.0).get_center()
	for character in board.query_characters(_query_shape, origin):
		var plant := character as Plant
		if plant == null or plant.faction == zombie.faction or not GameplayQuery.is_alive(plant):
			continue
		var coord: Variant = board.find_plant_grid_coord(plant)
		if coord != null and _is_ladder_target(plant) and board.get_ladder_at(coord) == null:
			return plant
	return null

func _target_at_saved_coord() -> Plant:
	var board := (get_parent() as Entity).context as Board
	if target_coord.x < 0 or board.get_ladder_at(target_coord) != null:
		return null
	for plant in board.get_plants_at(target_coord):
		if plant and _is_ladder_target(plant) and GameplayQuery.is_alive(plant):
			return plant
	return null

func _is_ladder_target(plant: Plant) -> bool:
	return plant.has_tag(&"nut") or plant.has_tag(&"ladder_target")
