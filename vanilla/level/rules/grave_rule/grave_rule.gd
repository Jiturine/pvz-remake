class_name GraveRule extends LawnBattleRule
## 墓碑机制，决定墓碑的生成规则、最终波出怪和特殊种植条件

## 最终波开始到墓碑出怪的延迟（秒）。
const FINAL_GRAVE_SPAWN_DELAY := 2.0
## 墓碑开始出现后，到最下排小推车入场的间隔（秒）。
const INITIAL_REVEAL_DURATION := 1.1

var config: GraveRuleConfig:
	get:
		return rule_config as GraveRuleConfig

var rng := RandomNumberGenerator.new()
var final_grave_countdown := -1.0
var final_graves_triggered := false


func setup(p_level: LawnBattleLevel, p_config: LawnBattleRuleConfig) -> void:
	super.setup(p_level, p_config)
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	assert(config != null, "GraveRule 需要 GraveRuleConfig 配置。")
	level.planting.blockers.append(_is_blocked_by_tombstone)
	waves.next_wave_approaching.connect(_on_wave_approaching)
	waves.wave_started.connect(_on_wave_started)


func initialize() -> void:
	rng.seed = randi()
	for column in mini(config.initial_graves_by_column.size(), level.board.get_grid_columns()):
		_add_graves_in_column(column, config.initial_graves_by_column[column], false)
	_pick_special_tombstone()

func save() -> Dictionary:
	return {
		"rng_seed": rng.seed,
		"rng_state": rng.state,
		"final_grave_countdown": final_grave_countdown,
		"final_graves_triggered": final_graves_triggered,
	}

func restore(data: Dictionary) -> void:
	rng.seed = data.get("rng_seed", 0)
	rng.state = data.get("rng_state", rng.state)
	final_grave_countdown = data.get("final_grave_countdown", -1.0)
	final_graves_triggered = data.get("final_graves_triggered", false)
	for tombstone in level.board.get_tombstones():
		if not tombstone.rise_started_emitted:
			_connect_rise_particle(tombstone)

## 让地下的墓碑开始升起，需要演出时间
func reveal_initial_graves() -> void:
	for tombstone in level.board.get_tombstones():
		if tombstone.rise_enabled:
			continue
		_connect_rise_particle(tombstone)
		tombstone.begin_rise()
	await level.wait_for(INITIAL_REVEAL_DURATION)

func start() -> void:
	level.add_battle_process_handler(_update)

func stop() -> void:
	level.remove_battle_process_handler(_update)

func dispose() -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	level.planting.blockers.erase(_is_blocked_by_tombstone)
	if waves.next_wave_approaching.is_connected(_on_wave_approaching):
		waves.next_wave_approaching.disconnect(_on_wave_approaching)
	if waves.wave_started.is_connected(_on_wave_started):
		waves.wave_started.disconnect(_on_wave_started)

func _update(delta: float) -> void:
	if final_grave_countdown < 0.0 or final_graves_triggered:
		return
	final_grave_countdown = maxf(final_grave_countdown - delta, 0.0)
	if final_grave_countdown <= 0.0:
		final_graves_triggered = true
		_spawn_zombies_from_graves()

func _on_wave_approaching() -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	var wave := waves.current_wave + 1
	if config.graves_per_flag_wave > 0 and waves.is_big_wave(wave):
		_add_random_graves(config.graves_per_flag_wave)

func _on_wave_started(wave: int) -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	if wave == waves.config.wave_num - 1 and not final_graves_triggered and final_grave_countdown < 0.0:
		final_grave_countdown = FINAL_GRAVE_SPAWN_DELAY

func _add_graves_in_column(column: int, count: int, with_particle: bool) -> void:
	var candidates: Array[int] = []
	for row in level.board.get_grid_rows():
		if _can_add_tombstone(Vector2i(column, row)):
			candidates.append(row)
	for ignored in mini(count, candidates.size()):
		var candidate_index := rng.randi_range(0, candidates.size() - 1)
		_create_tombstone(Vector2i(column, candidates.pop_at(candidate_index)), with_particle)

func _add_random_graves(count: int) -> void:
	var candidates: Array[Vector2i] = []
	var min_column := clampi(config.grave_spawn_columns.x, 0, level.board.get_grid_columns() - 1)
	var max_column := clampi(config.grave_spawn_columns.y, min_column, level.board.get_grid_columns() - 1)
	for column in range(min_column, max_column + 1):
		for row in level.board.get_grid_rows():
			var coord := Vector2i(column, row)
			if _can_add_tombstone(coord):
				candidates.append(coord)
	for ignored in mini(count, candidates.size()):
		if level.board.get_tombstones().size() >= config.max_graves:
			break
		var index := rng.randi_range(0, candidates.size() - 1)
		_create_tombstone(candidates.pop_at(index), true)

func _create_tombstone(coord: Vector2i, with_particle: bool) -> Tombstone:
	var tombstone := Global.entity_registry.create(&"tombstone", "classic") as Tombstone
	if tombstone == null:
		return null
	tombstone.configure(coord, false, rng.randi_range(0, 19), rng.randf_range(0.0, Tombstone.MAX_RANDOM_DELAY))
	if with_particle:
		_connect_rise_particle(tombstone)
	var position_comp := Component.require_comp(tombstone, Position3DComponent) as Position3DComponent
	position_comp.position_3d = level.board.coord_grid_to_3d(coord.x, coord.y)
	level.board.add_entity(tombstone)
	if with_particle:
		tombstone.begin_rise()
	return tombstone

func _connect_rise_particle(tombstone: Tombstone) -> void:
	var callback := _on_tombstone_rise_started.bind(tombstone)
	if not tombstone.rise_started.is_connected(callback):
		tombstone.rise_started.connect(callback)

func _on_tombstone_rise_started(tombstone: Tombstone) -> void:
	Global.audio_manager.play_sfx(&"dirt_rise")
	var rise := Global.entity_registry.create(&"tombstone_rise", "classic") as TombstoneRise
	if rise == null:
		return
	level.board.add_effect(rise, tombstone.global_position)

func _pick_special_tombstone() -> void:
	var graves := level.board.get_tombstones()
	if graves.is_empty():
		return
	var special := graves[rng.randi_range(0, graves.size() - 1)]
	special.configure(special.grid_coord, true, special.look_seed, special.rise_delay)

func _spawn_zombies_from_graves() -> void:
	for tombstone in level.board.get_tombstones():
		if tombstone.rise_elapsed < tombstone.rise_delay + Tombstone.RISE_DURATION:
			continue
		var zombie_id: StringName = &"normal_zombie" if rng.randi_range(0, 1) == 0 else &"conehead_zombie"
		var zombie := Global.entity_registry.create(zombie_id, "classic") as Zombie
		if zombie == null:
			continue
		zombie.faction = Character.Faction.Zombie
		var zombie_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		var tombstone_position_comp := Component.require_comp(tombstone, Position3DComponent) as Position3DComponent
		zombie_position_comp.position_3d = tombstone_position_comp.position_3d
		zombie.add_child(GraveRisingComponent.new())
		level.board.add_entity(zombie)
		zombie.place()

func _can_add_tombstone(coord: Vector2i) -> bool:
	var board := level.board
	return board.can_place_tombstone_at(coord) and not board.is_cell_occupied(coord.x, coord.y) \
		and board.get_tombstone_at(coord) == null

func _is_blocked_by_tombstone(plant_id: StringName, coord: Vector2i) -> bool:
	var has_tombstone := level.board.get_tombstone_at(coord) != null
	if Global.entity_registry.has_tag(plant_id, &"grave_remover"):
		return not has_tombstone
	return has_tombstone

func on_round_changed() -> void:
	final_grave_countdown = -1.0
	final_graves_triggered = false

func has_pending_spawns() -> bool:
	return not final_graves_triggered

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	var waves := battle.get_rule(&"vanilla:waves") as WaveRule
	if not settings is GraveRuleConfig:
		errors.append("需要 GraveRuleConfig 配置。")
	if battle.planting == null:
		errors.append("缺少 planting 机制。")
	if waves == null:
		errors.append("缺少波次规则。")
	if settings is GraveRuleConfig:
		if settings.max_graves < 0 or settings.graves_per_flag_wave < 0:
			errors.append("墓碑数量不能为负。")
		for count in settings.initial_graves_by_column:
			if count < 0:
				errors.append("初始墓碑数量不能为负。")
	return errors
