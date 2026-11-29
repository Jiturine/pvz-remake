class_name ZombieSpawner extends RefCounted
## 僵尸定点入场与蹦极空投辅助工具类

## 在明确指定的格子生成僵尸
static func spawn_at(board: Board, zombie_id: StringName, coord: Vector2i) -> Zombie:
	if coord.x < 0 or coord.x >= board.get_grid_columns() or coord.y < 0 or coord.y >= board.get_grid_rows():
		return null
	return spawn(board, zombie_id, board.coord_grid_to_3d(coord.x, coord.y))

## 创建僵尸并在指定三维位置入场
static func spawn(board: Board, zombie_id: StringName, position_3d: Vector3) -> Zombie:
	var zombie := Global.entity_registry.create(zombie_id, &"classic") as Zombie
	return place_created(board, zombie, position_3d)

## 将已完成配置的僵尸在指定三维位置入场
static func place_created(board: Board, zombie: Zombie, position_3d: Vector3) -> Zombie:
	zombie.faction = Character.Faction.Zombie
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.position_3d = position_3d
	position_comp.shadow_surface_z = board.get_ground_z(position_3d)
	board.add_entity(zombie)
	zombie.place()
	return zombie

## 生成空投
static func spawn_delivery(board: Board, zombie_id: StringName, coord: Vector2i) -> BungeeZombie:
	if coord.x < 0 or coord.x >= board.get_grid_columns() or coord.y < 0 or coord.y >= board.get_grid_rows():
		return null
	var zombie := Global.entity_registry.create(zombie_id, &"classic") as Zombie
	var carrier := Global.entity_registry.create(&"bungee_zombie", &"classic") as BungeeZombie
	var delivery_comp := Component.require_comp(carrier, BungeeZombieComponent) as BungeeZombieComponent
	delivery_comp.configure_delivery(zombie, coord)
	var position_3d := board.coord_grid_to_3d(coord.x, coord.y)
	place_created(board, zombie, position_3d)
	place_created(board, carrier, position_3d)
	return carrier

## 生成蹦极僵尸
static func spawn_bungee_in_column(board: Board, column: int, start_screen_y: float) -> BungeeZombie:
	var coord := pick_bungee_target(board, column)
	if coord.x < 0:
		return null
	var zombie := Global.entity_registry.create(&"bungee_zombie", &"classic") as BungeeZombie
	var gameplay_comp := Component.require_comp(zombie, BungeeZombieComponent) as BungeeZombieComponent
	gameplay_comp.configure_entry(start_screen_y)
	place_created(board, zombie, board.coord_grid_to_3d(coord.x, coord.y))
	return zombie

static func pick_bungee_target(board: Board, column: int = -1) -> Vector2i:
	var candidates: Array[Vector2i] = []
	var weights: Array[int] = []
	var reserved: Array[Vector2i] = []
	var sun_plants: Array[Plant] = []
	var targeted_sun_plants: Array[Plant] = []
	for plant in board.get_entities(&"plant"):
		if GameplayQuery.is_alive(plant as Plant) and Component.get_comp(plant, SunProduceComponent):
			sun_plants.append(plant as Plant)
	for entity in board.get_entities(&"zombie"):
		var other_comp := Component.get_comp(entity, BungeeZombieComponent) as BungeeZombieComponent
		if other_comp and GameplayQuery.is_alive(entity as Zombie) and other_comp.target_coord.x >= 0:
			reserved.append(other_comp.target_coord)
			var plant := BungeeZombieComponent.find_steal_target(board, other_comp.target_coord)
			if plant in sun_plants and plant not in targeted_sun_plants:
				targeted_sun_plants.append(plant)
	for row in board.get_grid_rows():
		for col in board.get_grid_columns():
			if column >= 0 and col != column:
				continue
			var coord := Vector2i(col, row)
			if coord in reserved:
				continue
			if board.get_tombstone_at(coord) != null:
				continue
			var plant := BungeeZombieComponent.find_steal_target(board, coord)
			if plant in sun_plants and targeted_sun_plants.size() >= sun_plants.size() - 1:
				continue
			if plant == null and not board.get_plants_at(coord).is_empty():
				continue
			candidates.append(coord)
			weights.append(10000 if plant else 1)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	var total_weight := 0
	for weight in weights:
		total_weight += weight
	var roll := randi_range(0, total_weight - 1)
	for index in weights.size():
		roll -= weights[index]
		if roll < 0:
			return candidates[index]
	return Vector2i(-1, -1)
