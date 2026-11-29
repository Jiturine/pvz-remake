class_name PlantingService extends RefCounted
## 能否种植植物的逻辑控制，并提交种植或预置

## 格子限制接收实体 ID 和绝对坐标，替换限制接收实际要移除的植物
var blockers: Array[Callable] = []
var replacement_blockers: Array[Callable] = []
var _level_ref: WeakRef
var _committing := false
var level: LawnBattleLevel:
	get:
		return _level_ref.get_ref() as LawnBattleLevel

func _init(owner_level: LawnBattleLevel) -> void:
	_level_ref = weakref(owner_level)

## 生成候选植物，等待确认可以种植时进入战场
func prepare_plant(entity_id: StringName, scenario: StringName = &"classic") -> Plant:
	var entity := Global.entity_registry.create(entity_id, scenario)
	var plant := entity as Plant
	if plant != null and Component.get_comp(plant, GridOccupancyComponent) != null \
			and Component.get_comp(plant, Position3DComponent) != null:
		return plant
	entity.free()
	return null

func query(candidate: Plant, coord: Vector2i) -> PlantingPlan:
	return _query(candidate, coord, false)


## 升级卡拿起前确认场上至少有一个能完成升级的位置。
func has_upgrade_location(candidate: Plant) -> bool:
	var board := level.board
	for row in board.get_grid_rows():
		for column in board.get_grid_columns():
			if query(candidate, Vector2i(column, row)).failure.is_empty():
				return true
	return false


## 按卡牌种植，费用在提交时按当前棋盘重新计算。
func plant_card(candidate: Plant, card: Card, coord: Vector2i) -> Plant:
	if not is_instance_valid(candidate) or candidate.entity_id != card.card_entity:
		return null
	var cost := level.economy.quote_card(card, level.board, level.config.upgrade_cost_increment)
	return _place(candidate, coord, cost, card is ImitaterCard, card.entity_scenario)


## 按格种植供命令和脚本调用。价格由调用方指定，种植检查照常执行。
func place_plant(entity_id: StringName, coord: Vector2i, cost: int = 0,
		scenario: StringName = &"classic") -> Plant:
	var candidate := prepare_plant(entity_id, scenario)
	if candidate == null:
		return null
	var planted := _place(candidate, coord, cost, false, scenario)
	if planted == null:
		candidate.free()
	return planted


## 关卡预置只检查棋盘边界和槽位冲突。
func preset_plant(entity_id: StringName, coord: Vector2i, scenario: StringName = &"classic") -> Plant:
	if _committing:
		return null
	var candidate := prepare_plant(entity_id, scenario)
	if candidate == null:
		return null
	var plan := _query(candidate, coord, true)
	if not plan.failure.is_empty():
		candidate.free()
		return null
	_committing = true
	level.board.begin_grid_update()
	_insert_plant(candidate, plan, level.config.mushrooms_sleep)
	level.board.end_grid_update()
	_committing = false
	return candidate


func _query(candidate: Plant, coord: Vector2i, preset: bool) -> PlantingPlan:
	var plan := PlantingPlan.new()
	plan.coord = coord
	plan.failure_coord = coord
	if not is_instance_valid(candidate) or candidate.get_parent() != null:
		plan.failure = &"invalid_candidate"
		return plan
	var board := level.board
	var occupancy := Component.get_comp(candidate, GridOccupancyComponent) as GridOccupancyComponent
	if occupancy == null or not occupancy.has_valid_footprint():
		plan.failure = &"invalid_footprint"
		return plan
	plan.cells = occupancy.cells_at(coord)
	if not _is_inside(board, coord):
		plan.failure = &"outside_board"
		return plan
	for cell in plan.cells:
		if not _is_inside(board, cell.coord):
			plan.failure = &"outside_board"
			return plan

	if not preset:
		for child in candidate.get_children():
			if child is PlantingRequirementComponent and child.enabled:
				plan.failure = child.evaluate(board, plan)
				if not plan.failure.is_empty():
					return plan
		if plan.replacements.is_empty():
			_add_first_aid_replacement(candidate, plan)
		for target in plan.replacements:
			if not is_instance_valid(target) or target.context != board or target.is_queued_for_deletion():
				plan.failure = &"invalid_replacement"
				return plan
			for blocker in replacement_blockers:
				if blocker.call(target):
					plan.failure = &"replacement_blocked"
					return plan
		var checked_cells := plan.cells
		if checked_cells.is_empty():
			checked_cells = [{"coord": coord, "slot": &""}]
		for cell in checked_cells:
			plan.failure = _check_cell(candidate, cell.coord, cell.slot, plan.requires_support)
			if not plan.failure.is_empty():
				plan.failure_coord = cell.coord
				return plan

	if not board.can_register_cells(null, plan.cells, plan.replacements):
		plan.failure = &"occupied"
		return plan
	plan.position_3d = _placement_position(plan)
	return plan


func _check_cell(candidate: Plant, coord: Vector2i, slot: StringName, requires_support: bool) -> StringName:
	var board := level.board
	if board.get_crater_at(coord) != null or board.is_ice_at(coord):
		return &"blocked_ground"
	if slot == &"bottom" and not board.get_plants_at(coord).is_empty():
		return &"occupied_bottom"
	if not slot.is_empty() and slot != &"bottom" and requires_support \
			and (board.is_water_row(coord.y) or board.requires_bottom_support(coord)) \
			and _get_support(coord) == null:
		return &"missing_support"
	for blocker in blockers:
		if blocker.call(candidate.entity_id, coord):
			return &"blocked_by_level"
	return &""


func _add_first_aid_replacement(candidate: Plant, plan: PlantingPlan) -> void:
	if not candidate.has_tag(&"first_aid"):
		return
	if not Global.game.player_manager.current_profile.unlocks.has(&"first_aid"):
		return
	for cell in plan.cells:
		var plant := level.board.get_plant(cell.coord, cell.slot)
		if not is_instance_valid(plant) or plant.is_queued_for_deletion() or plant.entity_id != candidate.entity_id:
			continue
		var health := Component.get_comp(plant, HealthComponent) as HealthComponent
		if health != null and health.current_health > 0 \
				and health.current_health < int(float(health.max_health) * 2.0 / 3.0) \
				and plant not in plan.replacements:
			plan.replacements.append(plant)


func _placement_position(plan: PlantingPlan) -> Vector3:
	var board := level.board
	if is_instance_valid(plan.position_target):
		var position := Component.require_comp(plan.position_target, Position3DComponent) as Position3DComponent
		return position.position_3d
	var result := board.coord_grid_to_3d(plan.coord.x, plan.coord.y)
	for cell in plan.cells:
		if cell.coord == plan.coord and cell.slot == &"bottom":
			return result
	var support := _get_support(plan.coord)
	if support != null:
		result.z = support.get_surface_height()
	return result


func _get_support(coord: Vector2i) -> PlantSupportComponent:
	for slot in [&"bottom", &"main"]:
		var plant := level.board.get_plant(coord, slot)
		if plant == null or plant.is_queued_for_deletion():
			continue
		var support := Component.get_comp(plant, PlantSupportComponent) as PlantSupportComponent
		if support != null:
			return support
	return null


func _place(candidate: Plant, coord: Vector2i, cost: int, imitated: bool, scenario: StringName) -> Plant:
	if _committing or cost < 0 or level.economy.current_sun < cost:
		return null
	var plan := query(candidate, coord)
	if not plan.failure.is_empty():
		return null

	var planted := candidate
	var target_id := candidate.entity_id
	if imitated:
		planted = prepare_plant(&"imitater")
		if planted == null:
			return null
		var imitater := Component.get_comp(planted, ImitaterComponent) as ImitaterComponent
		if imitater == null:
			planted.free()
			return null
		imitater.initialize({"imitated_entity": target_id, "target_scenario": scenario})
	var sleeping := level.config.mushrooms_sleep if plan.replacements.is_empty() else plan.replacements[0].is_sleeping

	_committing = true
	var board := level.board
	board.begin_grid_update()
	for target in plan.replacements:
		board.remove_plant_entity(target)
		target.queue_free()
	_insert_plant(planted, plan, sleeping)
	level.economy.spend_sun(cost)
	board.end_grid_update()
	level.battle_achievements.planted[target_id] = null
	level.plant_placed.emit(target_id, coord)
	_play_feedback(candidate, coord, planted)
	if imitated:
		candidate.free()
	_committing = false
	return planted

func _insert_plant(plant: Plant, plan: PlantingPlan, sleeping: bool) -> void:
	var position := Component.require_comp(plant, Position3DComponent) as Position3DComponent
	position.position_3d = plan.position_3d
	position.shadow_surface_z = plan.position_3d.z
	var occupancy := Component.require_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
	occupancy.set_cells(plan.cells)
	level.board.add_entity(plant)
	# place() 会立即推进动画，先设置环境才能直接显示初始睡眠姿态。
	plant.set_environment_sleeping(sleeping)
	plant.place()

func _play_feedback(candidate: Plant, coord: Vector2i, planted: Plant) -> void:
	if candidate.planting_feedback.is_valid():
		candidate.planting_feedback.call(planted)
		return
	var water := level.board.is_water_row(coord.y)
	Global.audio_manager.play_sfx(&"plant_water" if water else &"plant")
	var particle_id := &"planting_pool_particle" if water else &"planting_particle"
	var particle := Global.entity_registry.create(particle_id, &"classic") as Node2D
	if particle != null:
		level.board.add_effect(particle, planted.global_position)
		particle.z_index = planted.z_index + 1


func _is_inside(board: Board, coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.x < board.get_grid_columns() \
		and coord.y >= 0 and coord.y < board.get_grid_rows()


## 铲除世界坐标下的一株植物，返回被移除的植物
func shovel_at(world_position: Vector2) -> Plant:
	var plant := get_shovel_target_at(world_position)
	if plant == null:
		return null
	var grid_coord: Vector2i = level.board.find_plant_grid_coord(plant)
	var ladder := level.board.get_ladder_at(grid_coord)
	if ladder != null:
		ladder.queue_free()
	level.board.remove_plant_entity(plant)
	level.plant_shoveled.emit(plant.entity_id, grid_coord)
	plant.queue_free()
	return plant

## 按可见像素与绘制顺序选择植物，高亮和铲除共用此入口。
func get_shovel_target_at(world_position: Vector2) -> Plant:
	var selected: Plant
	var selected_sprite: Sprite2D
	var selected_z := -2147483648
	var selected_y := -INF
	for entity in level.board.get_entities(&"plant"):
		var plant := entity as Plant
		if plant == null or not _can_shovel(plant) or not plant.body.is_visible_in_tree():
			continue
		for node in plant.body.find_children("*", "Sprite2D", true, false):
			var sprite := node as Sprite2D
			if not _pixel_hit(sprite, world_position):
				continue
			var draw_z := _canvas_z(sprite)
			var draw_y := plant.global_position.y
			if selected_sprite == null or draw_z > selected_z \
					or (draw_z == selected_z and (draw_y > selected_y \
					or (is_equal_approx(draw_y, selected_y) and sprite.is_greater_than(selected_sprite)))):
				selected = plant
				selected_sprite = sprite
				selected_z = draw_z
				selected_y = draw_y
	return selected

## 保留铲除资格，不能拆掉仍承载其他植物的底座。
func _can_shovel(plant: Plant) -> bool:
	if plant.is_queued_for_deletion() or not GameplayQuery.is_alive(plant) or plant.entity_id == &"grave_buster":
		return false
	var occupancy := Component.get_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
	if occupancy == null or occupancy.cells.is_empty():
		return false
	for cell in occupancy.cells:
		if cell.slot == &"bottom":
			for other in level.board.get_plants_at(cell.coord):
				if other != plant:
					return false
	return true

## 内置透明像素检测处理当前帧、region、offset 和贴图翻转。
func _pixel_hit(sprite: Sprite2D, point: Vector2) -> bool:
	if not sprite.is_visible_in_tree() or sprite.texture == null:
		return false
	var item: CanvasItem = sprite
	while item != null:
		if item.modulate.a <= 0.0:
			return false
		item = item.get_parent() as CanvasItem
	return sprite.self_modulate.a > 0.0 and sprite.is_pixel_opaque(sprite.to_local(point))

func _canvas_z(item: CanvasItem) -> int:
	var result := item.z_index
	while item.z_as_relative:
		item = item.get_parent() as CanvasItem
		if item == null:
			break
		result += item.z_index
	return result
