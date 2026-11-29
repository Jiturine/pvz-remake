class_name LawnMowerRule extends LawnBattleRule
## 为每一行布置小推车并播放动画的规则

const ENTRY_DURATION := 0.25

var config: LawnMowerRuleConfig:
	get:
		return rule_config as LawnMowerRuleConfig

func setup(p_level: LawnBattleLevel, p_config: LawnBattleRuleConfig) -> void:
	super.setup(p_level, p_config)
	level.register_preparation_step(_enter_mowers)

func stop() -> void:
	level.unregister_preparation_step(_enter_mowers)

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	if not settings is LawnMowerRuleConfig:
		errors.append("需要 LawnMowerRuleConfig 配置。")
	elif is_instance_valid(battle.board):
		for row in settings.active_rows:
			if row < 0 or row >= battle.board.get_grid_rows():
				errors.append("小推车行号超出战场范围：%d。" % row)
	return errors

func _enter_mowers() -> void:
	var entrance := level.board.create_tween().set_parallel(true)
	var last_row := level.board.get_grid_rows() - 1
	var has_mowers := false
	for row in range(level.board.get_grid_rows() - 1, -1, -1):
		if not config.active_rows.is_empty() and row not in config.active_rows:
			continue
		var row_entity_id := _get_row_entity_id(row)
		if row_entity_id.is_empty():
			continue
		var mower := Global.entity_registry.create(row_entity_id, "classic")
		var position_comp := Component.require_comp(mower, Position3DComponent) as Position3DComponent
		var target := level.board.coord_grid_to_3d(0, row) - Vector3(0.7625, 0.0, 0.0) # TODO: 核实小推车位置
		target.z = level.board.get_ground_z(target)
		position_comp.position_3d = target - Vector3(0.5, 0.0, 0.0)
		level.board.add_entity(mower)
		mower.hide()
		entrance.tween_callback(mower.show).set_delay((last_row - row) * 0.05)
		entrance.tween_property(position_comp, "position_3d", target, ENTRY_DURATION) \
			.set_delay((last_row - row) * 0.05)
		has_mowers = true
	if has_mowers:
		await entrance.finished
	else:
		entrance.kill()


# 购买升级前仍在水路放普通小推车，否则替换为泳池清洁车。
func _get_row_entity_id(row: int) -> StringName:
	if level.board is RoofDay:
		return &"roof_cleaner" if Global.game.player_manager.current_profile.unlocks.has(&"roof_cleaner") else &""
	if not level.board.is_water_row(row):
		return config.entity_id
	if not Global.game.player_manager.current_profile.unlocks.has(&"pool_cleaner"):
		return config.entity_id
	return config.pool_entity_id
