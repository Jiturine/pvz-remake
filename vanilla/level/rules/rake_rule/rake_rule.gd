class_name RakeRule extends LawnBattleRule
## 开局生成钉耙的规则

var config: RakeRuleConfig:
	get:
		return rule_config as RakeRuleConfig

func initialize() -> void:
	place_rake(config.column)

func start() -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	if waves != null and not waves.forced_row_selectors.has(_select_rake_row):
		waves.forced_row_selectors.append(_select_rake_row)

func stop() -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	if waves != null:
		waves.forced_row_selectors.erase(_select_rake_row)

## 布置钉耙
func place_rake(column: int) -> void:
	var profile := Global.game.player_manager.current_profile
	var stock := profile.rake_uses
	if stock <= 0 or column < 0:
		return
	var rows: Array[int] = []
	for row in level.board.get_grid_rows():
		if not level.board.is_water_row(row) and (config.active_rows.is_empty() or row in config.active_rows):
			rows.append(row)
	if rows.is_empty():
		return
	var rake := Global.entity_registry.create(&"rake", &"classic") as Rake
	if rake == null:
		return
	var row: int = rows.pick_random()
	var position_comp := Component.require_comp(rake, Position3DComponent) as Position3DComponent
	position_comp.position_3d = level.board.coord_grid_to_3d(mini(column, level.board.get_grid_columns() - 1), row)
	position_comp.shadow_surface_z = position_comp.position_3d.z
	# 素材原点位于格子左上角右移20px处，实体仍以场地脚底锚点保存。
	var anchor_y := position_comp.position_3d.y - floorf(position_comp.position_3d.y)
	rake.body.position = Vector2(-20, -anchor_y * level.board.get_grid_cell_size().y)
	rake.z_index = row * Position3DComponent.DEPTH_LAYER_STRIDE - 1
	profile.rake_uses = maxi(0, stock - 1)
	if Global.game.player_manager.save_current_profile() != OK:
		profile.rake_uses = stock
		rake.free()
		push_error("钉耙库存保存失败，已取消布置。")
		return
	level.board.add_entity(rake)

func _select_rake_row(allowed_rows: Array[int]) -> int:
	for entity in level.board.get_entities(&"board_object"):
		if not entity is Rake or entity.is_queued_for_deletion():
			continue
		var rake_comp := Component.require_comp(entity, RakeComponent) as RakeComponent
		if rake_comp.phase != RakeComponent.Phase.Attracting:
			continue
		var position_comp := Component.require_comp(entity, Position3DComponent) as Position3DComponent
		var row := level.board.get_nearest_row(position_comp.position_3d)
		if row in allowed_rows:
			rake_comp.phase = RakeComponent.Phase.Waiting
			return row
	return -1

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if not settings is RakeRuleConfig:
		errors.append("需要 RakeRuleConfig 配置。")
	else:
		if settings.column < 0:
			errors.append("钉耙列号不能为负。")
		if battle != null and is_instance_valid(battle.board):
			for row in settings.active_rows:
				if row < 0 or row >= battle.board.get_grid_rows():
					errors.append("钉耙行号超出战场范围：%d。" % row)
	return errors
