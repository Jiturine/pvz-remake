class_name WaveRule extends LawnBattleRule

enum SpawnMode {
	Normal,
	Unlimited,
}
## 僵尸波次生成和出怪的规则

var row_filters: Array[Callable] = []

## 抽签前依次请求强制行，返回 -1 表示交给下一个选择器或随机抽样
var forced_row_selectors: Array[Callable] = []

var definitions: Dictionary[StringName, ZombieSpawnDefinition] = {}

var _unregistered := ZombieSpawnDefinition.new()

var config: WaveRuleConfig:
	get:
		return rule_config as WaveRuleConfig

# 原版冰道准入线为 x = 700，场地左缘为 x = 40，每格宽 80。
const BOBSLED_ICE_EDGE_LIMIT_X := (700.0 - 40.0) / 80.0
const NO_MOWER_WAVE := -100

var _row_count: int
var _row_weights: Array[float] = []
var _row_last_picked: Array[int] = []
var _row_second_last_picked: Array[int] = []
var _row_smooth_weights: Array[float] = []
var _row_mower_waves: Array[int] = []

## 生成的波次数据 Array[Array[StringName]] 保存每波次出怪的僵尸列表
var waves_data: Array[Array] = []

## 特殊关卡可接管整波的投放方式，返回该波初始总生命值。
var wave_spawn_handler: Callable


func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if not settings is WaveRuleConfig:
		errors.append("需要 WaveRuleConfig 配置。")
	elif settings.wave_num <= 0:
		errors.append("波次数量必须大于零。")
	elif settings.introduced_zombie_wave < -1 or settings.introduced_zombie_wave >= settings.wave_num:
		errors.append("僵尸介绍波次必须是 -1 或有效的零基波次索引。")
	return errors


func setup(p_level: LawnBattleLevel, settings: LawnBattleRuleConfig) -> void:
	# 生存模式会调整本局的候选清单、阶段和首波倒计时。
	super.setup(p_level, settings.duplicate(true) as WaveRuleConfig)
	level.ui.configure_progress_meter(
		{"wave_num": config.wave_num, "flag_waves": config.flag_waves}, true,
	)
	wave_started.connect(level.ui.on_wave_started)
	huge_wave_warning_started.connect(level.ui.show_huge_wave_warning)
	final_wave_approaching.connect(_show_final_wave_message)
	definitions.clear()
	if config.spawn_table != null:
		_copy_spawn_definitions(config.spawn_table.definitions)
	_copy_spawn_definitions(config.spawn_overrides)
	_initialize_row_state(level.board.get_grid_rows())
	level.board.lawn_mower_activated.connect(_on_lawn_mower_activated)


## 新局生成阵容；恢复时直接读取快照，不重新抽取随机波次。
func initialize() -> void:
	generate_waves()
	first_wave_countdown_begin()

func save() -> Dictionary:
	return {
		"show_final_wave_message": config.show_final_wave_message,
		"spawn_candidates": config.zombie_spawn_types.duplicate(),
		"first_wave_countdown": config.first_wave_countdown,
		"current_wave": current_wave,
		"current_countdown": current_countdown,
		"current_countdown_start": current_countdown_start,
		"huge_wave_count_down": huge_wave_count_down,
		"huge_wave_warning_started": _huge_wave_warning_started,
		"next_wave_announced": _next_wave_announced,
		"zombie_health_to_next_wave": zombie_health_to_next_wave,
		"zombie_health_wave_start": _zombie_health_wave_start,
		"all_waves_spawned": _all_waves_spawned,
		"waves_data": waves_data.duplicate(true),
		"row_last_picked": _row_last_picked.duplicate(),
		"row_second_last_picked": _row_second_last_picked.duplicate(),
		"row_weights": _row_weights.duplicate(),
		"row_mower_waves": _row_mower_waves.duplicate(),
	}

func restore(data: Dictionary) -> void:
	config.show_final_wave_message = data["show_final_wave_message"]
	config.zombie_spawn_types.assign(data["spawn_candidates"])
	config.first_wave_countdown = data["first_wave_countdown"]
	current_wave = data["current_wave"]
	level.ui.set_displayed_wave(current_wave)
	current_countdown = data["current_countdown"]
	current_countdown_start = data["current_countdown_start"]
	huge_wave_count_down = data["huge_wave_count_down"]
	_huge_wave_warning_started = data["huge_wave_warning_started"]
	_next_wave_announced = data["next_wave_announced"]
	zombie_health_to_next_wave = data["zombie_health_to_next_wave"]
	_zombie_health_wave_start = int(data.get("zombie_health_wave_start", 0))
	_all_waves_spawned = data["all_waves_spawned"]
	_row_last_picked.assign(data["row_last_picked"])
	_row_second_last_picked.assign(data["row_second_last_picked"])
	_row_weights.fill(0.0)
	if data.has("row_weights"):
		_row_weights.assign(data["row_weights"])
	_row_mower_waves.fill(NO_MOWER_WAVE)
	if data.has("row_mower_waves"):
		_row_mower_waves.assign(data["row_mower_waves"])
	waves_data.assign(data["waves_data"].duplicate(true))
	level.zombie_preview.waves_data = waves_data


func start() -> void:
	level.add_battle_process_handler(update)


func stop() -> void:
	level.remove_battle_process_handler(update)


func dispose() -> void:
	row_filters.clear()
	forced_row_selectors.clear()
	if level != null and is_instance_valid(level.board) \
			and level.board.lawn_mower_activated.is_connected(_on_lawn_mower_activated):
		level.board.lawn_mower_activated.disconnect(_on_lawn_mower_activated)
	wave_spawn_handler = Callable()


func _show_final_wave_message() -> void:
	if config.show_final_wave_message:
		level.ui.show_final_wave_message()

func _calculate_wave_power(wave: int) -> int:
	return floori(float(wave) / 3.0) + 1

func is_big_wave(cur_wave: int) -> bool:
	return is_configured_big_wave(cur_wave, config.wave_num, config.flag_waves)

static func is_configured_big_wave(cur_wave: int, total_waves: int, flag_waves: Array[int]) -> bool:
	return cur_wave >= 0 and cur_wave < total_waves and flag_waves.has(cur_wave)

static func is_valid_spawn_cost(cost: int, remaining_power: int) -> bool:
	return cost > 0 and cost <= remaining_power

func generate_waves() -> Array[Array]:
	var result: Array[Array]
	for cur_wave in range(config.wave_num):
		var remaining_power := _calculate_wave_power(cur_wave)
		var cur_wave_data := []
		if is_big_wave(cur_wave):
			var big_wave_normal_zombie_num := mini(remaining_power, 8)
			remaining_power = int(remaining_power * 2.5)
			for i in range(big_wave_normal_zombie_num):
				remaining_power -= _append_zombie(cur_wave_data, &"normal_zombie")
			remaining_power -= _append_zombie(cur_wave_data, &"flag_zombie")

		remaining_power *= maxi(config.zombie_spawn_rate, 0)
		if _should_spawn_introduced_zombie(cur_wave):
			remaining_power -= _append_zombie(
				cur_wave_data, config.introduced_zombie_type,
			)
		# 冒险模式每个周目的最终波都按本关候选名单补齐僵尸，雪人除外。
		if level is AdventureLevel and cur_wave == config.wave_num - 1:
			for zombie_type in config.zombie_spawn_types:
				if zombie_type != &"zombie_yeti" and zombie_type not in cur_wave_data:
					remaining_power -= _append_zombie(cur_wave_data, zombie_type)

		while remaining_power > 0:
			var zombie_type := _pick_wave_zombie(remaining_power, cur_wave)
			if zombie_type.is_empty():
				break
			remaining_power -= _append_zombie(cur_wave_data, zombie_type)

		result.append(cur_wave_data)

	waves_data = result
	level.zombie_preview.waves_data = waves_data
	return result

func _should_spawn_introduced_zombie(wave: int) -> bool:
	if config.introduced_zombie_type.is_empty():
		return false
	var introduced_wave := config.introduced_zombie_wave
	if introduced_wave == -1:
		introduced_wave = config.wave_num / 2
	return wave == introduced_wave or wave == config.wave_num - 1


func _append_zombie(wave: Array, zombie_type: StringName) -> int:
	wave.append(zombie_type)
	return get_spawn_definition(zombie_type).cost

# 返回空标识表示没有可抽取的候选，当前波应停止生成。
func _pick_wave_zombie(remaining_power: int, wave: int) -> StringName:
	var candidates: Array[StringName] = []
	var weights: Array[int] = []
	var total := 0
	for candidate in config.zombie_spawn_types:
		var weight := _get_candidate_weight(candidate, remaining_power, wave)
		if weight <= 0:
			continue
		candidates.append(candidate)
		weights.append(weight)
		total += weight
	if total == 0:
		return &""
	var pick := randi_range(0, total - 1)
	for index in candidates.size():
		pick -= weights[index]
		if pick < 0:
			return candidates[index]
	return &""

func _get_candidate_weight(zombie_id: StringName, remaining_power: int, wave: int) -> int:
	var definition := get_spawn_definition(zombie_id)
	if not _can_pick_candidate(definition.cost, definition.first_wave, remaining_power, wave):
		return 0
	return definition.weight


func _can_pick_candidate(cost: int, first_wave: int, remaining_power: int, wave: int) -> bool:
	if config.spawn_mode == SpawnMode.Unlimited:
		return cost > 0
	return wave + 1 >= first_wave and is_valid_spawn_cost(cost, remaining_power)


#region 波次刷新

## 当前波刚开始时的倒计时
var current_countdown_start: float = 0.0

## 当前波目前的倒计时
var current_countdown: float = 0.0

var huge_wave_count_down: float = 0
var _huge_wave_warning_started: bool = false
var current_wave: int = -1
var zombie_health_to_next_wave: int = -1

signal next_wave_approaching
## 旗帜波进入原版 750cs 的大波预警阶段时发出。
signal huge_wave_warning_started
## 任意关卡即将生成最后一波时发出；最后一波不要求是旗帜波。
signal final_wave_approaching
signal wave_started(wave: int)
signal all_waves_spawned

var _all_waves_spawned: bool = false

func has_spawned_all_waves() -> bool:
	return _all_waves_spawned
var _next_wave_announced := false
var _zombie_health_wave_start := 0

func calculate_total_zombie_health_in_wave() -> int:
	var result: int = 0
	for zombie in level.board.get_entities(&"zombie"):
		if zombie.faction != Character.Faction.Zombie or not GameplayQuery.is_alive(zombie):
			continue
		var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
		var single_zombie_health := health_comp.get_current_total_health()
		result += single_zombie_health
	return result

func first_wave_countdown_begin():
	current_wave = -1
	_row_mower_waves.fill(NO_MOWER_WAVE)
	level.ui.set_displayed_wave(-1)
	huge_wave_count_down = 0.0
	_all_waves_spawned = false
	_huge_wave_warning_started = false
	_next_wave_announced = false
	zombie_health_to_next_wave = -1
	current_countdown = config.first_wave_countdown
	current_countdown_start = current_countdown

func update(delta: float):
	# 高频调用入口只推进计时和波次，实体创建集中在 spawn_wave。
	if current_wave >= 0:
		_update_progress_target()
	if _all_waves_spawned:
		return

	if huge_wave_count_down > 0:
		var previous_countdown := huge_wave_count_down
		huge_wave_count_down -= delta
		Global.game.main_music_playback.update_huge_wave_countdown(previous_countdown, huge_wave_count_down)
		if previous_countdown > 7.25 and huge_wave_count_down <= 7.25:
			Global.audio_manager.play_sfx(&"huge_wave")
		if huge_wave_count_down > 0:
			return
		huge_wave_count_down = 0.0
		_announce_next_wave()
		# 原版在大波倒计时结束后把普通波计时设为 1cs，下一次更新生成。
		current_countdown = 0.01
		return

	# 原版对普通波和旗帜波使用同一套剩余血量提前刷新逻辑。45 秒只是上限，
	# 上一波清理得足够快时，经过至少 4 秒即可压缩到最后 2 秒。
	if zombie_health_to_next_wave >= 0 and current_countdown > 2.0 \
			and current_countdown_start - current_countdown > 4.0 \
			and calculate_total_zombie_health_in_wave() <= zombie_health_to_next_wave:
		current_countdown = 2.0

	if current_countdown < 0.05:
		if is_big_wave(current_wave + 1) and not _huge_wave_warning_started:
			_huge_wave_warning_started = true
			huge_wave_count_down = 7.5
			huge_wave_warning_started.emit()
			return
		if not is_big_wave(current_wave + 1):
			_announce_next_wave()

	if current_countdown < 0:
		if current_wave + 1 >= config.wave_num:
			_all_waves_spawned = true
			all_waves_spawned.emit()
			return
		next_wave_approaching.emit()
		current_wave += 1
		spawn_wave(current_wave)
		wave_started.emit(current_wave)
		_huge_wave_warning_started = false
		_next_wave_announced = false
		huge_wave_count_down = 0.0
		if current_wave == config.wave_num - 1:
			_all_waves_spawned = true
			all_waves_spawned.emit()
			return
		if is_big_wave(current_wave + 1):
			# 原版进入旗帜波前要求上一波全部清空，才允许把 45 秒上限压缩。
			zombie_health_to_next_wave = 0
			current_countdown = config.before_flag_countdown
		else:
			current_countdown = config.normal_wave_countdown + randf_range(0.0, config.countdown_range)
		current_countdown_start = current_countdown

	current_countdown -= delta


func _update_progress_target() -> void:
	# 波内取时间和伤害比例中的较大值，上限为当前波对应的进度区间。
	var wave_progress := 1.0 - current_countdown / maxf(current_countdown_start, 0.01)
	if zombie_health_to_next_wave >= 0 and _zombie_health_wave_start > 0 and not _all_waves_spawned:
		var damage_target := maxi(1, _zombie_health_wave_start - zombie_health_to_next_wave)
		var damage_done := _zombie_health_wave_start - calculate_total_zombie_health_in_wave()
		wave_progress = maxf(wave_progress, float(damage_done) / damage_target)
	var intervals := maxi(config.wave_num - 1, 1)
	var progress := (current_wave + clampf(wave_progress, 0.0, 1.0)) / intervals
	level.ui.set_wave_progress(1.0 if _all_waves_spawned else progress)


func _announce_next_wave() -> void:
	if _next_wave_announced:
		return
	_next_wave_announced = true
	if current_wave == -1:
		Global.audio_manager.play_sfx(&"awooga")
	elif is_big_wave(current_wave + 1):
		Global.audio_manager.play_sfx(&"siren")
	if current_wave + 1 == config.wave_num - 1:
		final_wave_approaching.emit()

#endregion

#region 实例化并放置僵尸

func spawn_wave(wave: int):
	if wave_spawn_handler.is_valid():
		var total_health := int(wave_spawn_handler.call(wave))
		_zombie_health_wave_start = total_health
		zombie_health_to_next_wave = int(randf_range(0.5, 0.65) * total_health)
		return
	var zombie_health_wave_start: int = 0
	for zombie_name in waves_data[wave]:
		var spawn_ids: Array[StringName] = [zombie_name]
		# Board::SpawnZombieWave 在全场没有足够长的冰道时用四只普僵替代雪橇小队。
		if zombie_name == &"bobsled_zombie" and not _can_spawn_bobsled():
			spawn_ids.assign([
				&"normal_zombie", &"normal_zombie",
				&"normal_zombie", &"normal_zombie",
			])
		for spawn_id in spawn_ids:
			var allowed_rows := _get_allowed_rows(spawn_id, wave)
			if allowed_rows.is_empty():
				continue
			var row_index := _choose_row(allowed_rows, wave)
			var zombie := Global.entity_registry.create(spawn_id, "classic") as Zombie
			if zombie == null:
				continue
			var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
			zombie_health_wave_start += health_comp.get_current_total_health()
			zombie.faction = Character.Faction.Zombie


			var target_pos_3d := level.board.coord_grid_to_3d(8, row_index) \
					+ Vector3(1.25 + randf_range(0.5, 1.0), 0.0, 0.0)
			if spawn_id == &"bungee_zombie":
				var coord := ZombieSpawner.pick_bungee_target(level.board)
				if coord.x < 0:
					zombie_health_wave_start -= health_comp.get_current_total_health()
					zombie.free()
					continue
				target_pos_3d = level.board.coord_grid_to_3d(coord.x, coord.y)
			ZombieSpawner.place_created(level.board, zombie, target_pos_3d)
			# 只统计正式波次生成的雪人，预览与图鉴实例不触发。
			if spawn_id == &"zombie_yeti" and config.unlock_yeti_achievement:
				Global.game.achievement_manager.unlock(&"vanilla:zombologist")

	_zombie_health_wave_start = zombie_health_wave_start
	zombie_health_to_next_wave = int(randf_range(0.5, 0.65) * zombie_health_wave_start)


func _can_spawn_bobsled() -> bool:
	for row in range(_row_count):
		var road := level.board.get_ice_road(row)
		if road != null and road.time_left > 0.0 and road.min_x < BOBSLED_ICE_EDGE_LIMIT_X:
			return true
	return false


func _get_allowed_rows(zombie_id: StringName, wave: int) -> Array[int]:
	var result: Array[int] = []
	var definition := get_spawn_definition(zombie_id)
	var has_pool := false
	for row in range(_row_count):
		var is_water := level.board.is_water_row(row)
		if is_water:
			has_pool = true
			if not definition.can_spawn_in_pool or wave < definition.first_pool_wave:
				continue
		elif definition.pool_only:
			continue
		if row == 0 and not _can_spawn_giants_on_top_row() \
				and zombie_id in [&"gargantuar", &"giga_gargantuar"]:
			continue
		if zombie_id == &"bobsled_zombie":
			var road := level.board.get_ice_road(row)
			if road == null or road.time_left <= 0.0:
				continue
		result.append(row)
	if zombie_id == &"dancing_zombie" and not has_pool:
		result.erase(0)
		result.erase(_row_count - 1)
	for filter in row_filters:
		result.assign(filter.call(zombie_id, wave, result))
	return result


func _can_spawn_giants_on_top_row() -> bool:
	return false


func _initialize_row_state(row_count: int) -> void:
	_row_count = row_count
	_row_weights.resize(row_count)
	_row_last_picked.resize(row_count)
	_row_second_last_picked.resize(row_count)
	_row_smooth_weights.resize(row_count)
	_row_mower_waves.resize(row_count)
	_row_mower_waves.fill(NO_MOWER_WAVE)


func _on_lawn_mower_activated(row: int) -> void:
	# 原版 mCurrentWave 指向下一波；此处的 current_wave 是上一波已投放的索引。
	_row_mower_waves[row] = current_wave + 1


func _get_base_row_weight(row: int, wave: int) -> float:
	var waves_since_mower := wave - _row_mower_waves[row]
	if waves_since_mower <= 1:
		return 0.01
	if waves_since_mower == 2:
		return 0.5
	return 1.0


func _choose_row(allowed_rows: Array[int], wave: int) -> int:
	for selector in forced_row_selectors:
		var forced_row := int(selector.call(allowed_rows))
		if forced_row in allowed_rows:
			# 原版钉耙沿用上次计算的权重来更新历史，并跳过随机抽签。
			_record_row_pick(forced_row)
			return forced_row

	var total_weight := 0.0
	for row in range(_row_count):
		_row_weights[row] = _get_base_row_weight(row, wave) if row in allowed_rows else 0.0
		total_weight += _row_weights[row]

	var total_smooth_weight := 0.0
	for row in range(_row_count):
		var probability := _row_weights[row] / total_weight
		var recent_weight := (6.0 * _row_last_picked[row] * probability \
			+ 6.0 * probability - 3.0) / 4.0
		var previous_weight := (_row_second_last_picked[row] * probability \
			+ probability - 1.0) / 4.0
		_row_smooth_weights[row] = probability * clampf(
			recent_weight + previous_weight, 0.01, 100.0)
		total_smooth_weight += _row_smooth_weights[row]

	var random_value := randf_range(0.0, total_smooth_weight)
	var accumulated := 0.0
	var selected_row: int = allowed_rows.back()
	for row in range(_row_count):
		accumulated += _row_smooth_weights[row]
		if _row_weights[row] > 0.0 and accumulated >= random_value:
			selected_row = row
			break

	_record_row_pick(selected_row)
	return selected_row


func _record_row_pick(selected_row: int) -> void:
	for row in range(_row_count):
		if _row_weights[row] > 0.0:
			_row_last_picked[row] += 1
			_row_second_last_picked[row] += 1
	_row_second_last_picked[selected_row] = _row_last_picked[selected_row]
	_row_last_picked[selected_row] = 0

#endregion



func _copy_spawn_definitions(source: Dictionary[StringName, ZombieSpawnDefinition]) -> void:
	for entity_id in source:
		if source[entity_id] != null:
			definitions[entity_id] = source[entity_id].duplicate(true)


## 未配置的类型不参与预算抽取；固定生成仍可自行创建实体。
func get_spawn_definition(entity_id: StringName) -> ZombieSpawnDefinition:
	return definitions.get(entity_id, _unregistered)
