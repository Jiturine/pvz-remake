class_name RoofAmbushRule extends LawnBattleRule
## 屋顶空投规则

var _countdown := -1.0
var _spawned := false
const SPAWN_DELAY := 2.0

var config: RoofAmbushRuleConfig:
	get:
		return rule_config as RoofAmbushRuleConfig

func setup(p_level: LawnBattleLevel, p_config: LawnBattleRuleConfig) -> void:
	super.setup(p_level, p_config)
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	waves.final_wave_approaching.connect(_on_final_wave)

func save() -> Dictionary:
	return {
		"countdown": _countdown, 
		"spawned": _spawned
	}

func restore(data: Dictionary) -> void:
	_countdown = data.get("countdown", -1.0)
	_spawned = data.get("spawned", false)

func start() -> void:
	level.add_battle_process_handler(_update)

func stop() -> void:
	level.remove_battle_process_handler(_update)

func dispose() -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	if waves.final_wave_approaching.is_connected(_on_final_wave):
		waves.final_wave_approaching.disconnect(_on_final_wave)

func _on_final_wave() -> void:
	if not _spawned and _countdown < 0.0:
		_countdown = SPAWN_DELAY

func _update(delta: float) -> void:
	if _spawned or _countdown < 0.0:
		return
	_countdown -= delta
	if _countdown > 0.0:
		return
	_spawned = true
	var cells: Array[Vector2i] = []
	for col in range(4, level.board.get_grid_columns()):
		for row in level.board.get_grid_rows():
			cells.append(Vector2i(col, row))
	for index in mini(config.zombie_count, cells.size()):
		var coord: Vector2i = cells.pop_at(randi_range(0, cells.size() - 1))
		ZombieSpawner.spawn_delivery(level.board, _pick_zombie(), coord)

# 原版 PickGraveRisingZombieType 使用僵尸准入和 pick weight，点数变量不参与抽取。
func _pick_zombie() -> StringName:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	var candidates: Array[StringName] = []
	var weights: Array[int] = []
	var total := 0
	for id in [&"normal_zombie", &"conehead_zombie", &"buckethead_zombie"]:
		if id not in waves.config.zombie_spawn_types:
			continue
		var weight: int = waves.get_spawn_definition(id).weight
		if weight > 0:
			candidates.append(id)
			weights.append(weight)
			total += weight
	var roll := randi_range(0, maxi(total - 1, 0))
	for index in candidates.size():
		roll -= weights[index]
		if roll < 0:
			return candidates[index]
	return &"normal_zombie"


func on_round_changed() -> void:
	_countdown = -1.0
	_spawned = false


func has_pending_spawns() -> bool:
	return not _spawned

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	var waves := battle.get_rule(&"vanilla:waves") as WaveRule
	if not settings is RoofAmbushRuleConfig:
		errors.append("需要 RoofAmbushRuleConfig 配置。")
	if waves == null:
		errors.append("缺少波次规则。")
	if settings is RoofAmbushRuleConfig and settings.zombie_count < 0:
		errors.append("屋顶伏击数量不能为负。")
	if is_instance_valid(battle.board):
		var has_roof := false
		for row in battle.board.get_grid_rows():
			has_roof = has_roof or battle.board.requires_bottom_support(Vector2i(4, row))
		if battle.board.get_grid_columns() <= 4 or not has_roof:
			errors.append("屋顶伏击需要屋顶支撑地形及第五列之后的落点。")
	return errors
