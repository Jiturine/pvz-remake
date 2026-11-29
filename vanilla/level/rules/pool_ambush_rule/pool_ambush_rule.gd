class_name PoolAmbushRule extends LawnBattleRule
## 泳池僵尸突袭的规则

## 最终波预警到泳池突袭的延迟（秒）
const SPAWN_DELAY := 2.0

var config: PoolAmbushRuleConfig:
	get:
		return rule_config as PoolAmbushRuleConfig
var countdown := -1.0
var spawned := false


func setup(p_level: LawnBattleLevel, p_config: LawnBattleRuleConfig) -> void:
	super.setup(p_level, p_config)
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	waves.final_wave_approaching.connect(_on_final_wave_approaching)

func save() -> Dictionary:
	return {
		"countdown": countdown, 
		"spawned": spawned
	}

func restore(data: Dictionary) -> void:
	countdown = float(data.get("countdown", -1.0))
	spawned = bool(data.get("spawned", false))

func on_round_changed() -> void:
	countdown = -1.0
	spawned = false

func start() -> void:
	level.add_battle_process_handler(_update)

func stop() -> void:
	level.remove_battle_process_handler(_update)

func _on_final_wave_approaching() -> void:
	if not spawned and countdown < 0.0:
		countdown = SPAWN_DELAY

func _update(delta: float) -> void:
	if spawned or countdown < 0.0:
		return
	countdown -= delta
	if countdown <= 0.0:
		_spawn_ambush()

func _spawn_ambush() -> void:
	spawned = true
	countdown = 0.0
	var candidates: Array[Vector2i] = []
	for column in range(5, mini(9, level.board.get_grid_columns())):
		for row in level.board.get_grid_rows():
			if level.board.is_water_row(row):
				candidates.append(Vector2i(column, row))
	for _index in mini(config.zombie_count, candidates.size()):
		var cell: Vector2i = candidates.pop_at(randi_range(0, candidates.size() - 1))
		_spawn_zombie(cell)

func _spawn_zombie(cell: Vector2i) -> void:
	var zombie_id := _pick_zombie_id()
	var zombie := Global.entity_registry.create(zombie_id, &"classic") as NormalZombieBase
	if zombie == null:
		return
	zombie.faction = Character.Faction.Zombie

	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.position_3d = level.board.coord_grid_to_3d(cell.x, cell.y)
	level.board.add_entity(zombie)
	(Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).start_pool_rise()
	zombie.place()


func _pick_zombie_id() -> StringName:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	var ids: Array[StringName] = []
	var weights: Array[int] = []
	var total := 0
	for zombie_id in [&"normal_zombie", &"conehead_zombie", &"buckethead_zombie"]:
		if zombie_id not in waves.config.zombie_spawn_types:
			continue
		var weight: int = waves.get_spawn_definition(zombie_id).weight
		if weight <= 0:
			continue
		ids.append(zombie_id)
		weights.append(weight)
		total += weight
	if ids.is_empty():
		return &"normal_zombie"
	var pick := randi_range(0, total - 1)
	for index in ids.size():
		pick -= weights[index]
		if pick < 0:
			return ids[index]
	return ids.back()



func has_pending_spawns() -> bool:
	return not spawned

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	var waves := battle.get_rule(&"vanilla:waves") as WaveRule
	if not settings is PoolAmbushRuleConfig:
		errors.append("需要 PoolAmbushRuleConfig 配置。")
	if waves == null:
		errors.append("缺少波次规则。")
	if settings is PoolAmbushRuleConfig and settings.zombie_count < 0:
		errors.append("泳池伏击数量不能为负。")
	if is_instance_valid(battle.board):
		var has_water := false
		for row in battle.board.get_grid_rows():
			has_water = has_water or battle.board.is_water_row(row)
		if not has_water or battle.board.get_grid_columns() <= 5:
			errors.append("泳池伏击需要水行及第六列之后的落点。")
	return errors
