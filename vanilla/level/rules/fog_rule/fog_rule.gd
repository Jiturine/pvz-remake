class_name FogRule extends LawnBattleRule
## 迷雾规则

const FOG_TEXTURE := preload("res://vanilla/scenes/boards/fog/fog_.png")
const NORMAL_FADE_IN_PER_SECOND := 300.0
const NORMAL_CLEAR_PER_SECOND := 600.0
const BLOW_FADE_IN_PER_SECOND := 100.0
const BLOW_CLEAR_PER_SECOND := 200.0
const BLOW_START_CLEAR_PER_SECOND := 4000.0
const BLOW_DURATION := 40.0
const BLOW_RETURN_TIME := 20.0
const INTRO_DURATION := 2.0

var config: FogRuleConfig:
	get:
		return rule_config as FogRuleConfig
var fog_amounts: Array[PackedFloat32Array] = []
var cell_looks: Array[PackedInt32Array] = []
var fog_offset := 0.0
var blown_time := 0.0
var main_counter := 0.0
var rng := RandomNumberGenerator.new()
var renderer: FogRenderer
var _intro_tween: Tween

func setup(p_level: LawnBattleLevel, p_config: LawnBattleRuleConfig) -> void:
	super.setup(p_level, p_config)
	level.register_preparation_step(roll_in)
	level.phase_changed.connect(_on_phase_changed)

func initialize() -> void:
	rng.seed = randi()
	fog_offset = _preview_fog_offset()
	_create_grid(true)
	_create_renderer()
	# 预览开始前保持隐藏，由关卡阶段切换显示右侧雾层。
	renderer.hide()

## 在僵尸预览与选卡时显示退到右侧的雾层，不推进战斗计时。
func show_preview() -> void:
	if not is_instance_valid(renderer):
		return
	blown_time = 0.0
	_set_intro_offset(_preview_fog_offset())
	renderer.show()

func _on_phase_changed(phase: LawnBattleLevel.Phase) -> void:
	if phase == LawnBattleLevel.Phase.Preview:
		show_preview()

func _preview_fog_offset() -> float:
	return (1065.0 - config.left_fog_column * 80.0) * level.board.get_grid_cell_size().x / 80.0

func save() -> Dictionary:
	return {
		"fog_amounts": fog_amounts,
		"cell_looks": cell_looks,
		"fog_offset": fog_offset,
		"blown_time": blown_time,
		"main_counter": main_counter,
		"rng_seed": rng.seed,
		"rng_state": rng.state,
	}

func restore(data: Dictionary) -> void:
	if _intro_tween:
		_intro_tween.kill()
	fog_amounts.assign(data.get("fog_amounts", []))
	cell_looks.assign(data.get("cell_looks", []))
	fog_offset = data.get("fog_offset", 0.0)
	blown_time = data.get("blown_time", 0.0)
	main_counter = data.get("main_counter", 0.0)
	rng.seed = data.get("rng_seed", 0)
	rng.state = data.get("rng_state", rng.state)
	if fog_amounts.is_empty() or cell_looks.is_empty():
		_create_grid(true)
	_create_renderer()

## 迷雾入场
func roll_in() -> void:
	renderer.show()
	blown_time = 0.0
	_set_intro_offset(fog_offset)
	_intro_tween = level.board.create_tween()
	_intro_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_method(_set_intro_offset, fog_offset, 0.0, INTRO_DURATION)
	await _intro_tween.finished

func _set_intro_offset(value: float) -> void:
	fog_offset = value
	# 雾层移动时按当前位置重建灯光遮罩，不推进战斗计时。
	_fade_fog_in(255.0)
	_clear_around_lights(255.0)
	renderer.sync(fog_offset, main_counter)

func start() -> void:
	level.add_battle_process_handler(_update)

func stop() -> void:
	level.remove_battle_process_handler(_update)

func dispose() -> void:
	level.unregister_preparation_step(roll_in)
	if level.phase_changed.is_connected(_on_phase_changed):
		level.phase_changed.disconnect(_on_phase_changed)
	if _intro_tween:
		_intro_tween.kill()
	if is_instance_valid(renderer):
		renderer.queue_free()

## 迷雾被吹走
func blow_away() -> void:
	blown_time = BLOW_DURATION

func _create_grid(fill_fog: bool) -> void:
	fog_amounts.clear()
	cell_looks.clear()
	for x in level.board.get_grid_columns():
		var amounts := PackedFloat32Array()
		amounts.resize(level.board.get_grid_rows() + 1)
		var looks := PackedInt32Array()
		looks.resize(level.board.get_grid_rows())
		for y in looks.size():
			looks[y] = rng.randi_range(0, 19)
		for y in amounts.size():
			amounts[y] = (200.0 if x == config.left_fog_column else 255.0) \
				if fill_fog and x >= config.left_fog_column else 0.0
		fog_amounts.append(amounts)
		cell_looks.append(looks)

func _create_renderer() -> void:
	if not is_instance_valid(renderer):
		renderer = FogRenderer.new()
		level.board.add_child(renderer)
	renderer.configure(level.board, FOG_TEXTURE, fog_amounts, cell_looks)
	renderer.sync(fog_offset, main_counter)

func _update(delta: float) -> void:
	main_counter += delta * 100.0
	_update_blow(delta)
	var fade_in_speed := NORMAL_FADE_IN_PER_SECOND
	var clear_speed := NORMAL_CLEAR_PER_SECOND
	if blown_time > BLOW_RETURN_TIME:
		fade_in_speed = BLOW_START_CLEAR_PER_SECOND
		clear_speed = BLOW_START_CLEAR_PER_SECOND
	elif blown_time > 0.0:
		fade_in_speed = BLOW_FADE_IN_PER_SECOND
		clear_speed = BLOW_CLEAR_PER_SECOND
	_fade_fog_in(fade_in_speed * delta)
	_clear_around_lights(clear_speed * delta)
	renderer.sync(fog_offset, main_counter)

func _clear_around_lights(amount: float) -> void:
	for entity in level.board.get_entities(&"plant"):
		var plant := entity as Plant
		if not plant.placed or plant.is_queued_for_deletion():
			continue
		var fog_light_comp := Component.get_comp(plant, FogLightComponent) as FogLightComponent
		if fog_light_comp and fog_light_comp.enabled and fog_light_comp.clear_strength > 0.0:
			_clear_around_plant(plant, fog_light_comp, amount)

func _update_blow(delta: float) -> void:
	if blown_time <= 0.0:
		fog_offset = 0.0
		return
	blown_time = maxf(blown_time - delta, 0.0)
	var max_offset := _max_fog_offset()
	if blown_time > BLOW_RETURN_TIME:
		fog_offset = minf(fog_offset * 1.1 + level.board.get_grid_cell_size().x / 16.0, max_offset)
	else:
		var t := 1.0 - blown_time / BLOW_RETURN_TIME
		fog_offset = max_offset * (1.0 - _ease_out(t))


func _fade_fog_in(amount: float) -> void:
	for x in range(config.left_fog_column, fog_amounts.size()):
		var maximum := 200.0 if x == config.left_fog_column else 255.0
		for y in fog_amounts[x].size():
			fog_amounts[x][y] = minf(fog_amounts[x][y] + amount, maximum)


func _clear_around_plant(plant: Plant, fog_light_comp: FogLightComponent, base_amount: float) -> void:
	var coord_value: Variant = level.board.find_plant_grid_coord(plant)
	if coord_value == null:
		return
	var coord: Vector2i = coord_value
	var extent := fog_light_comp.grid_half_extents
	var amount := base_amount * fog_light_comp.clear_strength
	var fog_offset_cells := roundi(fog_offset / level.board.get_grid_cell_size().x)
	for x in range(maxi(config.left_fog_column, coord.x - extent.x - fog_offset_cells), mini(fog_amounts.size() - 1, coord.x + extent.x - fog_offset_cells) + 1):
		for y in range(maxi(0, coord.y - extent.y), mini(level.board.get_grid_rows(), coord.y + extent.y) + 1):
			var offset := Vector2i(x + fog_offset_cells - coord.x, y - coord.y)
			if fog_light_comp.affects_offset(offset):
				fog_amounts[x][y] = maxf(fog_amounts[x][y] - amount, 0.0)


func _ease_out(value: float) -> float:
	return 1.0 - (1.0 - value) * (1.0 - value)


## 推出地图和当前可见区域，并补偿雾片向左覆盖的边距。
func _max_fog_offset() -> float:
	var board := level.board
	var width := board.get_grid_cell_size().x
	var right := board.coord_grid_to_2d(board.get_grid_columns() - 1, 0).x + width * 0.5
	var viewport_right: Vector2 = board.get_viewport().get_visible_rect().end
	var visible_right: Vector2 = board.get_viewport().get_canvas_transform().affine_inverse() * viewport_right
	right = maxf(right, visible_right.x)
	var left := board.coord_grid_to_2d(config.left_fog_column, 0).x - width * (0.5 + 55.0 / 80.0)
	return maxf(0.0, right - left + width * 0.5)

## 轮间选卡回到右侧预览位置，准备阶段重新播放回雾。
func prepare_selection() -> void:
	show_preview()

func on_round_changed() -> void:
	prepare_selection()

func prepare_next_round() -> void:
	await roll_in()

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	if not settings is FogRuleConfig:
		errors.append("需要 FogRuleConfig 配置。")
	if settings is FogRuleConfig and is_instance_valid(battle.board):
		if settings.left_fog_column < 0 or settings.left_fog_column >= battle.board.get_grid_columns():
			errors.append("迷雾左边界必须位于战场列范围内。")
		var spacing := battle.board.get_grid_cell_size()
		if spacing.x <= 0.0 or spacing.y <= 0.0:
			errors.append("迷雾需要正向的水平与垂直投影格距。")
	return errors
