class_name BattleCommands extends RefCounted
## 局内命令

var _level_ref: WeakRef
var level: LawnBattleLevel:
	get:
		return _level_ref.get_ref() as LawnBattleLevel

func _init(owner_level: LawnBattleLevel) -> void:
	_level_ref = weakref(owner_level)

func register_commands() -> void:
	Global.command_manager.register_command(
		&"classic_level", &"sun", _sun_command,
		"设置当前持有的阳光数量", "sun <sun_num>",
	)
	Global.command_manager.register_command(
		&"classic_level",
		&"spawn",
		_spawn_command,
		"在当前战场生成实体",
		"spawn <entity_id> (--pos <x>,<y>,<z> | --grid <col>,<row>) [--scenario <id>]",
		_complete_spawn_command,
		[&"pos", &"grid", &"scenario"],
	)


## 只修改经济余额
func _sun_command(positional: Array, options: Dictionary) -> Variant:
	if positional.size() != 1 or not options.is_empty():
		return {"error": "用法：sun <sun_num>，sun_num 必须是非负整数"}
	var value := str(positional[0])
	if not value.is_valid_int() or value.to_int() < 0:
		return {"error": "sun_num 必须是非负整数"}
	level.economy.set_sun(value.to_int())
	return "当前阳光已设为 %d" % level.economy.current_sun

func _spawn_command(positional: Array, options: Dictionary) -> Variant:
	if positional.size() != 1:
		return {"error": "用法：spawn <entity_id> (--pos <x>,<y>,<z> | --grid <col>,<row>) [--scenario <id>]"}
	var entity_id := StringName(str(positional[0]))
	var definition := Global.entity_registry.get_definition(entity_id)
	if definition == null:
		return {"error": "未注册的实体：%s" % entity_id}
	for option_name in options:
		if option_name not in [&"pos", &"grid", &"scenario"]:
			return {"error": "未知选项：--%s" % option_name}
	var scenario := &"classic"
	if options.has(&"scenario"):
		var values: Array = options[&"scenario"]
		if values.size() != 1 or str(values[0]).is_empty() or definition.category != &"plant":
			return {"error": "--scenario 需要一个植物的装配情境 ID。"}
		scenario = StringName(str(values[0]))
	var has_pos := options.has(&"pos")
	var has_grid := options.has(&"grid")
	if has_pos == has_grid:
		return {"error": "必须且只能指定 --pos 或 --grid。"}

	if has_grid:
		var grid_values := _parse_command_numbers(options[&"grid"], 2)
		if grid_values.is_empty():
			return {"error": "--grid 需要两个整数，例如 --grid 4,2 或 --grid=4,2。"}
		var grid := Vector2i(int(grid_values[0]), int(grid_values[1]))
		if grid.x < 0 or grid.x >= level.board.get_grid_columns() \
				or grid.y < 0 or grid.y >= level.board.get_grid_rows():
			return {"error": "格子超出战场范围：%s" % grid}
		if definition.category == &"plant":
			var plant := level.planting.place_plant(entity_id, grid, 0, scenario)
			if plant == null:
				return {"error": "无法在格子 %s 正常种植 %s。" % [grid, entity_id]}
			return "已在格子 %s 生成 %s。" % [grid, entity_id]
		return _spawn_debug_entity(entity_id, level.board.coord_grid_to_3d(grid.x, grid.y), grid)

	var position_values := _parse_command_numbers(options[&"pos"], 3)
	if position_values.is_empty():
		return {"error": "--pos 需要三个数字，例如 --pos 8.5,2.8,0 或 --pos=8.5,2.8,0。"}
	return _spawn_debug_entity(
		entity_id,
		Vector3(position_values[0], position_values[1], position_values[2]),
		Vector2i(-1, -1), scenario,
	)

func _complete_spawn_command(context: Dictionary) -> Array[String]:
	if context.positional_index == 0 and context.active_option.is_empty() \
			and not str(context.current).begins_with("--"):
		var entity_ids: Array[String] = []
		for entity_id in Global.entity_registry.get_entity_ids():
			entity_ids.append(str(entity_id))
		return entity_ids
	return []

func _spawn_debug_entity(entity_id: StringName, position_3d: Vector3, grid: Vector2i,
		scenario: StringName = &"classic") -> Variant:
	if Global.entity_registry.get_definition(entity_id).category == &"zombie":
		ZombieSpawner.spawn(level.board, entity_id, position_3d)
		return "已生成 %s。" % entity_id
	var entity := Global.entity_registry.create(entity_id, scenario)
	if entity == null:
		return {"error": "实体 %s 创建失败。" % entity_id}
	var position_comp := Component.get_comp(entity, Position3DComponent) as Position3DComponent
	if position_comp == null:
		entity.queue_free()
		return {"error": "实体 %s 没有 Position3DComponent，不能放入战场。" % entity_id}
	if entity is Tombstone:
		var board := level.board
		var ground_position := Vector3(position_3d.x, position_3d.y, board.get_ground_z(position_3d))
		var field_position := board.coord_3d_to_2d(ground_position)
		var coord := grid if grid.x >= 0 else board.coord_2d_to_grid(field_position)
		if not board.coord_2d_is_in_grid(field_position) or not board.can_place_tombstone_at(coord):
			entity.free()
			return {"error": "墓碑只能放在棋盘内的陆地格。"}
		entity.configure(coord)
	position_comp.position_3d = position_3d
	position_comp.shadow_surface_z = level.board.get_ground_z(position_3d)
	level.board.add_entity(entity)
	if entity is Tombstone:
		entity.begin_rise()
	if entity is Plant:
		(entity as Plant).set_environment_sleeping(level.config.mushrooms_sleep)
	if entity is Character:
		(entity as Character).place()
	var location := "格子 %s" % grid if grid.x >= 0 else "坐标 %s" % position_3d
	return "已在%s生成 %s。" % [location, entity_id]


func _parse_command_numbers(values: Array, expected_count: int) -> Array[float]:
	if values.size() != 1:
		return []
	var parts := str(values[0]).split(",", true)
	if parts.size() != expected_count:
		return []
	var result: Array[float] = []
	for part in parts:
		part = part.strip_edges()
		if not part.is_valid_float():
			return []
		result.append(part.to_float())
	return result
