@abstract class_name Board extends Position3DField
## 战场空间

enum ShadowType {
	Day,
	Night
}

const COMMON_PLANT_SHADOWS := [
	preload("res://vanilla/entities/plants/plantshadow.png"),
	preload("res://vanilla/entities/plants/plantshadow2.png"),
]

const COMMON_PROJECTILE_SHADOWS := [
	preload("res://vanilla/entities/projectiles/projectile_shadow.png"),
	preload("res://vanilla/entities/projectiles/projectile_shadow2.png"),
]

## 植物、僵尸与投射物共用的阴影类型；专用阴影保留各自贴图。
@export var shadow_type := ShadowType.Day

## 放置所有植物的节点
@export var plants_node: Node2D

## 放置所有僵尸的节点
@export var zombies_node: Node2D

## 放置所有弹射物的节点
@export var projectiles_node: Node2D

## 放置所有掉落物的节点
@export var drop_items_node: Node2D

## 放置所有特效的节点
@export var effects_node: Node2D

## 放置其他实体的节点
@export var others_node: Node2D

## 场景相机
@export var camera: MainGameCamera

signal plant_grid_changed(coord: Vector2i)

## 实体已进入本战场上下文，包含动态生成、预置与读档实体。
signal entity_entered(entity: Entity)

## 该行的小推车或清洁车已启动。
signal lawn_mower_activated(row: int)

## 弹坑外观类型
@export var crater_surface: Crater.Surface = Crater.Surface.LAWN_DAY

## 用于3D物理的id
var space_rid: RID

## 每格保存若干 [slot: StringName, plant: Plant]；不同 slot 可以共存。
var plant_grid: Array[Array] = []
var _grid_update_depth := 0
var _changed_grid_cells: Array[Vector2i] = []

#region 坐标相关

@abstract func get_grid_columns() -> int

@abstract func get_grid_rows() -> int

@abstract func is_under_ground(pos: Vector3) -> bool

## 返回指定水平位置处的场地表面高度
func get_ground_z(_pos: Vector3) -> float:
	return 0.0

## 返回指定位置的水面高度
func get_water_surface_z(pos: Vector3) -> float:
	return get_ground_z(pos)


## 返回冰道可延伸到的最左位置
func get_ice_road_left_boundary() -> float:
	return -55.0 / 80.0

@abstract func is_in_water(pos: Vector3) -> bool

## 3D坐标下右边界x
@abstract func get_grid_right_boundary() -> float

## 投射物可在种植区右侧额外半格内索敌和命中。
func get_projectile_right_boundary() -> float:
	return get_grid_right_boundary() + 0.5

## 场地行类型是否为水路
@abstract func is_water_row(_row: int) -> bool

## 场地是否包含水路
func has_water_rows() -> bool:
	for row in get_grid_rows():
		if is_water_row(row):
			return true
	return false

## 返回地表类型相同的相邻行
func get_adjacent_ground_rows(row: int) -> Array[int]:
	var result: Array[int] = []
	for candidate in [row - 1, row + 1]:
		if candidate >= 0 and candidate < get_grid_rows() \
				and is_water_row(candidate) == is_water_row(row):
			result.append(candidate)
	return result


## 返回距离指定位置最近的行。
func get_nearest_row(position_3d: Vector3) -> int:
	var nearest := 0
	var nearest_distance := INF
	for row in get_grid_rows():
		var distance := absf(coord_grid_to_3d(0, row).y - position_3d.y)
		if distance < nearest_distance:
			nearest = row
			nearest_distance = distance
	return nearest


func notify_lawn_mower_activated(mower: Entity) -> void:
	var position_comp := Component.require_comp(mower, Position3DComponent) as Position3DComponent
	lawn_mower_activated.emit(get_nearest_row(position_comp.position_3d))

## 此格是否要求 main 槽植物先有 bottom 槽承载物
func requires_bottom_support(_coord: Vector2i) -> bool:
	return false

## 此格是否属于可以直接种植地刺等植物的坚固地面
func has_solid_ground(coord: Vector2i) -> bool:
	return not is_water_row(coord.y) and not requires_bottom_support(coord)

## 格子坐标 → 格子中心的 2D 坐标
@abstract func coord_grid_to_2d(col: int, row: int) -> Vector2

## 规则渲染使用的投影格距；坐标换算应能外推相邻格，单行地图也可查询。
func get_grid_cell_size() -> Vector2:
	var origin := coord_grid_to_2d(0, 0)
	return Vector2(coord_grid_to_2d(1, 0).x - origin.x, coord_grid_to_2d(0, 1).y - origin.y)

## 2D 坐标 → 最近的格子坐标 [col, row]
@abstract func coord_2d_to_grid(pos: Vector2) -> Vector2i

## 2D 坐标是否在网格内
@abstract func coord_2d_is_in_grid(pos: Vector2) -> bool

## 3D 逻辑坐标 -> 2D 渲染坐标。
@abstract func coord_3d_to_2d(_coord: Vector3) -> Vector2

## 格子坐标 → 格子放置植物等时的3D中心坐标
@abstract func coord_grid_to_3d(col: int, row: int) -> Vector3

#endregion

#region 场景实体

## 清空的是运行时索引，不会删除植物节点。
func clear_plant_grid() -> void:
	plant_grid.clear()
	for row in get_grid_rows():
		var row_entries: Array = []
		row_entries.resize(get_grid_columns())
		for col in get_grid_columns():
			row_entries[col] = []
		plant_grid.append(row_entries)


func is_cell_occupied(col: int, row: int) -> bool:
	if row < 0 or row >= get_grid_rows() or col < 0 or col >= get_grid_columns():
		return true
	var entries := plant_grid[row][col] as Array
	_prune_invalid_plants(entries)
	return not entries.is_empty()


## 场地自身造成的硬阻挡统一在这里判断；关卡再组合机制附加条件。
func get_crater_surface(coord: Vector2i) -> Crater.Surface:
	if is_water_row(coord.y):
		return Crater.Surface.POOL_NIGHT \
			if crater_surface == Crater.Surface.LAWN_NIGHT \
			else Crater.Surface.POOL_DAY
	return crater_surface


func get_ice_road(row: int) -> IceRoad:
	for entity in get_entities(&"board_object"):
		if entity is IceRoad and (entity as IceRoad).row == row:
			return entity as IceRoad
	return null


## 刷新已有冰道，尚未铺冰时创建对应实体。
func refresh_ice_road(row: int, min_x: float, visual_y: float = NAN) -> void:
	var road := get_ice_road(row)
	if road:
		road.refresh(min_x, visual_y)
		return
	road = Global.entity_registry.create(&"ice_road") as IceRoad
	road.setup(self, row, min_x, visual_y)
	add_entity(road)


func is_ice_at(coord: Vector2i) -> bool:
	var road := get_ice_road(coord.y)
	return road != null and road.covers_col(coord.x)


func place_plant(plant: Plant, coord: Vector2i, slot: StringName) -> void:
	# 2D 位置由 Position3DComponent 投影；这里不能重新写格子基准位置，否则
	# 会覆盖花盆高度、睡莲浮动等已经体现在真实 z 中的偏移。
	register_plant_in_grid(plant, coord, slot)


func get_plants_at(coord: Vector2i) -> Array[Plant]:
	var result: Array[Plant] = []
	if not _is_valid_grid_coord(coord):
		return result
	var entries := plant_grid[coord.y][coord.x] as Array
	_prune_invalid_plants(entries)
	for entry in entries:
		if entry[1] is Plant:
			result.append(entry[1] as Plant)
	return result


func get_plant(coord: Vector2i, slot: StringName) -> Plant:
	return get_grid_entity(coord, slot) as Plant


func get_grid_entity(coord: Vector2i, slot: StringName) -> Entity:
	if not _is_valid_grid_coord(coord):
		return null
	var entries := plant_grid[coord.y][coord.x] as Array
	_prune_invalid_plants(entries)
	for entry in entries:
		if entry[0] == slot:
			return entry[1] as Entity
	return null


func has_plant(coord: Vector2i, slot: StringName) -> bool:
	return get_plant(coord, slot) != null


func find_plant_grid_coord(plant: Plant) -> Variant:
	var occupancy_comp := Component.get_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
	if occupancy_comp == null or occupancy_comp.cells.is_empty():
		return null
	return occupancy_comp.cells[0].coord

func remove_plant_entity(plant: Plant) -> void:
	var occupancy_comp := Component.get_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
	if occupancy_comp != null:
		occupancy_comp.set_cells([])
	unregister_grid_entity(plant)

## 等到多格替换提交完成，再通知种子栏和其他格位观察者。
func begin_grid_update() -> void:
	_grid_update_depth += 1


func end_grid_update() -> void:
	_grid_update_depth -= 1
	if _grid_update_depth > 0:
		return
	var changed := _changed_grid_cells
	_changed_grid_cells = []
	for coord in changed:
		plant_grid_changed.emit(coord)


func _notify_grid_cell_changed(coord: Vector2i) -> void:
	if _grid_update_depth == 0:
		plant_grid_changed.emit(coord)
	elif coord not in _changed_grid_cells:
		_changed_grid_cells.append(coord)


func unregister_grid_entity(entity: Entity) -> void:
	for row in get_grid_rows():
		for col in get_grid_columns():
			var entries := plant_grid[row][col] as Array
			for index in range(entries.size() - 1, -1, -1):
				if entries[index][1] == entity:
					entries.remove_at(index)
					_notify_grid_cell_changed(Vector2i(col, row))

func can_register_cells(entity: Entity, cells: Array[Dictionary], ignored: Array = []) -> bool:
	var seen: Dictionary = {}
	for cell in cells:
		var raw_slot: Variant = cell.get("slot")
		if not cell.get("coord") is Vector2i or not (raw_slot is StringName or raw_slot is String):
			return false
		var coord: Vector2i = cell.coord
		var slot := StringName(raw_slot)
		if not _is_valid_grid_coord(coord) or slot.is_empty():
			return false
		var key := Vector3i(coord.x, coord.y, 0)
		if not seen.has(key):
			seen[key] = []
		if slot in seen[key]:
			return false
		seen[key].append(slot)
		for entry in plant_grid[coord.y][coord.x]:
			if entry[0] == slot and is_instance_valid(entry[1]) and entry[1] != entity and entry[1] not in ignored:
				return false
	return true

func register_grid_entity(entity: Entity, coord: Vector2i, slot: StringName) -> void:
	(plant_grid[coord.y][coord.x] as Array).append([slot, entity])
	_notify_grid_cell_changed(coord)

func register_plant_in_grid(plant: Plant, coord: Vector2i, slot: StringName) -> void:
	var occupancy_comp := Component.require_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
	var next := occupancy_comp.cells.duplicate(true)
	next.append({"coord": coord, "slot": slot})
	occupancy_comp.set_cells(next)


# 正常离场由占格组件撤销索引；查询时再清理已释放实体的残留引用。
func _prune_invalid_plants(entries: Array) -> void:
	for index in range(entries.size() - 1, -1, -1):
		if not is_instance_valid(entries[index][1]):
			entries.remove_at(index)


func _is_valid_grid_coord(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.x < get_grid_columns() \
		and coord.y >= 0 and coord.y < get_grid_rows()


## Category 描述实体的语义类别，只有场地负责将其映射到具体场景树结构。
func get_category_container(category: StringName) -> Node2D:
	match category:
		&"plant": return plants_node
		&"zombie": return zombies_node
		&"projectile": return projectiles_node
		# 僵尸碎片与角色共用 Y 排序层级，使头部能根据场地深度自然穿过其他僵尸
		# 的前方或后方。
		&"debris": return zombies_node
		&"collectible": return drop_items_node
		&"effect": return effects_node
		&"board_object": return others_node
	push_error("Board: 不支持实体类别 '%s'。" % category)
	return others_node


func add_entity(entity: Entity) -> void:
	get_category_container(entity.category).add_child(entity)
	_enter_entity(entity)


## 激活随场景预先放置的实体；动态实体则由 add_entity() 直接激活。
func enter_existing_entities() -> void:
	for entity in get_all_entities():
		_enter_entity(entity)


func _enter_entity(entity: Entity) -> void:
	apply_entity_shadow(entity)
	if entity is Tombstone:
		var position_comp := Component.get_comp(entity, Position3DComponent) as Position3DComponent
		if not can_place_tombstone_at(entity.grid_coord) \
				or (position_comp != null and is_in_water(position_comp.position_3d)):
			push_error("墓碑只能放在棋盘内的陆地格：%s。" % entity.grid_coord)
			entity.hide()
			entity.queue_free()
			return
	# 任何死亡或清场路径最终都会离开节点树，因此在这里建立统一的离场通知。
	if not entity.tree_exiting.is_connected(entity.exit_context):
		entity.tree_exiting.connect(entity.exit_context, CONNECT_ONE_SHOT)
	entity.enter_context(self)
	entity_entered.emit(entity)


## 新建、预置和读档实体共用场地阴影，不改变尺寸、颜色及显隐。
func apply_entity_shadow(entity: Entity) -> void:
	var shadow: Sprite2D
	var textures: Array
	if entity is Plant or entity is Zombie:
		shadow = (entity as Character).shadow
		textures = COMMON_PLANT_SHADOWS
	elif entity is Projectile:
		shadow = entity.get_node_or_null("Shadow") as Sprite2D
		textures = COMMON_PROJECTILE_SHADOWS
	else:
		return
	if shadow != null and shadow.texture in textures:
		shadow.texture = textures[shadow_type]


func get_entities(category: StringName) -> Array[Entity]:
	var result: Array[Entity] = []
	for child in get_category_container(category).get_children():
		if child is Entity and child.category == category:
			result.append(child)
	return result


func get_all_entities() -> Array[Entity]:
	var result: Array[Entity] = []
	for container in _entity_containers():
		for child in container.get_children():
			if child is Entity:
				result.append(child)
	return result


func clear_entities() -> void:
	for entity in get_all_entities():
		entity.queue_free()
	clear_plant_grid()


func _entity_containers() -> Array[Node2D]:
	return [plants_node, zombies_node, projectiles_node, drop_items_node, effects_node, others_node]


func get_crater_at(coord: Vector2i) -> Crater:
	for child in others_node.get_children():
		if not child is Crater:
			continue
		var position_comp := Component.require_comp(child, Position3DComponent) as Position3DComponent
		if coord_2d_to_grid(coord_3d_to_2d(position_comp.position_3d)) == coord:
			return child as Crater
	return null


func get_ladder_at(coord: Vector2i) -> Ladder:
	for entity in get_entities(&"board_object"):
		if entity is Ladder and not entity.is_queued_for_deletion() and entity.grid_coord == coord:
			return entity as Ladder
	return null


## 墓碑的落点必须是棋盘内的陆地格。
func can_place_tombstone_at(coord: Vector2i) -> bool:
	return _is_valid_grid_coord(coord) and not is_water_row(coord.y)


func get_tombstone_at(coord: Vector2i) -> Tombstone:
	for tombstone in get_tombstones():
		if tombstone.grid_coord == coord:
			return tombstone
	return null


func get_tombstones() -> Array[Tombstone]:
	var result: Array[Tombstone] = []
	for child in others_node.get_children():
		if child is Tombstone and not child.is_queued_for_deletion():
			result.append(child)
	return result


## 将场景效果按世界坐标挂入统一效果层。新节点入树前不应直接写 global_position。
func add_effect(effect: Node2D, world_position: Vector2) -> void:
	effect.position = effects_node.to_local(world_position)
	effects_node.add_child(effect)

## 返回当前场地上的角色。具体玩法不应直接依赖 Plants/Zombies 容器结构。
func get_characters() -> Array[Character]:
	var result: Array[Character] = []
	for category in [&"plant", &"zombie"]:
		for child in get_entities(category):
			if child is Character:
				result.append(child)
	return result


## 执行一次 3D 形状查询，并把同一角色的多个 Geometry 合并为一个结果。
## 敌我、血量和特殊标签属于具体玩法规则，由调用方继续判断。
func query_characters(shape: Shape3D, origin: Vector3) -> Array[Character]:
	var result: Array[Character] = []
	var seen: Dictionary[Character, bool] = {}
	for geometry_comp in intersect(shape, origin):
		var character := geometry_comp.get_parent() as Character
		if character != null and not seen.has(character):
			seen[character] = true
			result.append(character)
	return result

#endregion

#region 物理查询

## 返回与指定形状相交的全部 GeometryComponent
## 按形状查询几何体；可选 basis 用于旋转查询盒等定向范围。
func intersect(shape: Shape3D, origin: Vector3, basis := Basis.IDENTITY) -> Array[GeometryComponent]:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(basis, origin)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = 1

	var space_state := _get_space_direct_state()
	var results := space_state.intersect_shape(query, maxi(GeometryComponent._rid_to_component.size(), 1))
	var geometry_components: Array[GeometryComponent] = []

	for result in results:
		var collider_rid: RID = result.get("rid", RID())
		var geo_comp := GeometryComponent._rid_to_component.get(collider_rid, null) as GeometryComponent
		if not geo_comp:
			continue
		geometry_components.append(geo_comp)
		
	return geometry_components

#endregion

func _ready() -> void:
	clear_plant_grid()
	space_rid = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(space_rid, true)

func _exit_tree() -> void:
	if space_rid.is_valid():
		PhysicsServer3D.free_rid(space_rid)
		space_rid = RID()

func _get_space_direct_state() -> PhysicsDirectSpaceState3D:
	return PhysicsServer3D.space_get_direct_state(space_rid)
