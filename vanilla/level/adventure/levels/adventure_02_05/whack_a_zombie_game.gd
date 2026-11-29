class_name WhackAZombieGame extends RefCounted
## 锤僵尸小游戏的控制逻辑

## 新一轮开始时发出零基波次索引
signal wave_started(wave_index: int)

## 最后一轮进入三秒准备阶段时发出
signal final_wave_started

## 普通僵尸被锤死时发出其世界位置与视口位置。
signal normal_zombie_whacked(world_position: Vector2, viewport_position: Vector2)

## 最后一轮结束且敌对僵尸清空时发出。
signal completed

## 任一僵尸越过房屋边界时发出。
signal failed

const TOTAL_WAVES := 8
const INITIAL_GRAVE_COUNT := 9
const WAVE_INTERVAL := 20.0
const INITIAL_DELAY := 2.0
const GRAVE_REPLENISH_TIME := 1.0
const SPAWN_WINDOW_END := 3.0
const FINAL_WAVE_DELAY := 3.0
const RISE_DURATION := 0.5
const HIT_RADIUS := 45.0
const HIT_CENTER_OFFSET := Vector2(0.0, -20.0)
const HELMET_DAMAGE := 900
const GRAVE_COLUMNS := Vector2i(3, 8)

const DOUBLE_CHANCE: Array[int] = [0, 30, 10, 10, 15, 18]
const TRIPLE_CHANCE: Array[int] = [0, 0, 0, 0, 10, 13]
const BUCKET_CHANCE: Array[int] = [0, 0, 0, 10, 15, 15]
const CONE_CHANCE: Array[int] = [0, 0, 30, 30, 30, 30]
var _zombie_ids: Dictionary[int, bool] = {}
var _loot_rule: WhackZombieLootRule
var _owner_ref: WeakRef
var level: AdventureLevel:
	get:
		return _owner_ref.get_ref() as AdventureLevel
var board: Board
var rng := RandomNumberGenerator.new()
var current_wave := 0
var wave_countdown := INITIAL_DELAY
var spawn_countdown := 0.0
var running := false
var _grave_replenished := false
var _completion_emitted := false


func _init(p_level: AdventureLevel) -> void:
	_owner_ref = weakref(p_level)
	board = p_level.board
	_loot_rule = p_level.get_rule(&"vanilla:whack_zombie_loot") as WhackZombieLootRule
	assert(_loot_rule != null, "打僵尸玩法需要配置 WhackZombieLootRule。")


## 建立新局的九块墓碑，并选出一块特殊外观墓碑。
func initialize_new_game() -> void:
	rng.seed = randi()
	_add_graves(INITIAL_GRAVE_COUNT, false)
	var graves := board.get_tombstones()
	if not graves.is_empty():
		var special := graves[rng.randi_range(0, graves.size() - 1)]
		special.configure(special.grid_coord, true, special.look_seed, special.rise_delay)
	level.planting.blockers.append(is_planting_blocked)


## 让开场时位于地下的墓碑开始升起。
func reveal_initial_graves() -> void:
	for tombstone in board.get_tombstones():
		_connect_tombstone_rise(tombstone)
		tombstone.begin_rise()


## 开始推进小游戏计时。
func start() -> void:
	if running:
		return
	running = true
	level.add_process_handler(update)


## 停止小游戏并清除向关卡注册的入口。
func stop() -> void:
	running = false
	level.remove_process_handler(update)
	level.planting.blockers.erase(is_planting_blocked)


## 推进波次计时、生成间隔及逃入房屋判定。
func update(delta: float) -> void:
	if not running:
		return
	if _has_zombie_reached_house():
		stop()
		failed.emit()
		return
	if current_wave == TOTAL_WAVES and wave_countdown <= 0.0:
		_try_complete()
		return

	var previous_countdown := wave_countdown
	wave_countdown = maxf(wave_countdown - delta, 0.0)
	if current_wave > 0 and not _grave_replenished \
			and previous_countdown > GRAVE_REPLENISH_TIME \
			and wave_countdown <= GRAVE_REPLENISH_TIME:
		_grave_replenished = true
		_add_graves(maxi(1, 5 - board.get_tombstones().size()), true)

	if wave_countdown <= 0.0:
		_begin_next_wave()
		return
	if wave_countdown < SPAWN_WINDOW_END:
		return
	spawn_countdown -= delta
	if spawn_countdown <= 0.0:
		_spawn_group()


## 按 45px 圆形范围锤击画面层级最高的僵尸
func whack(world_position: Vector2, viewport_position: Vector2) -> bool:
	var zombie := _find_hit_zombie(world_position + HIT_CENTER_OFFSET)
	if zombie == null:
		return false
	var helmet_comp := _get_active_helmet(zombie)
	if helmet_comp:
		if helmet_comp is BucketArmorComponent:
			Global.audio_manager.play_sfx(&"shield_hit")
		elif helmet_comp is ConeArmorComponent or helmet_comp is FootballHelmetArmorComponent \
				or helmet_comp is DiggerHelmetArmorComponent:
			Global.audio_manager.play_sfx(&"plastic_hit")
		var helmet_health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
		helmet_health_comp.take_damage(HELMET_DAMAGE, {"source": level,
			"armor_mode": &"bypass_front_shield", "stop_at_armor": true})
		return true

	Global.audio_manager.play_sfx(&"bonk")
	normal_zombie_whacked.emit(zombie.global_position, viewport_position)
	_loot_rule.process_whack(zombie, rng)
	var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
	health_comp.take_damage(health_comp.current_health, {
		"source": level,
		"armor_mode": &"bypass_front_shield",
		"corpse_mode": &"remove",
	})
	return true


## 返回墓碑对普通种植的阻挡规则。
func is_planting_blocked(plant_id: StringName, coord: Vector2i) -> bool:
	var has_tombstone := board.get_tombstone_at(coord) != null
	if Global.entity_registry.has_tag(plant_id, &"grave_remover"):
		return not has_tombstone
	return has_tombstone


## 保存独立于战场实体快照的小游戏计时状态。
func save() -> Dictionary:
	return {
		"zombie_ids": _zombie_ids.duplicate(),
		"rng_seed": rng.seed,
		"rng_state": rng.state,
		"current_wave": current_wave,
		"wave_countdown": wave_countdown,
		"spawn_countdown": spawn_countdown,
		"running": running,
		"grave_replenished": _grave_replenished,
		"completion_emitted": _completion_emitted,
	}


## 恢复小游戏状态；战场实体由 LawnBattleLevel 的通用快照负责恢复。
func restore(data: Dictionary) -> void:
	_zombie_ids.assign(data["zombie_ids"])
	rng.seed = data.get("rng_seed", 0)
	rng.state = data.get("rng_state", rng.state)
	current_wave = data.get("current_wave", 0)
	wave_countdown = data.get("wave_countdown", INITIAL_DELAY)
	spawn_countdown = data.get("spawn_countdown", 0.0)
	running = data.get("running", false)
	_grave_replenished = data.get("grave_replenished", false)
	_completion_emitted = data.get("completion_emitted", false)
	level.planting.blockers.append(is_planting_blocked)
	if running:
		level.add_process_handler(update)


func _begin_next_wave() -> void:
	if current_wave >= TOTAL_WAVES:
		return
	current_wave += 1
	_grave_replenished = false
	wave_countdown = WAVE_INTERVAL
	spawn_countdown = FINAL_WAVE_DELAY if current_wave == TOTAL_WAVES else 0.01
	wave_started.emit(current_wave - 1)
	if current_wave == TOTAL_WAVES:
		final_wave_started.emit()


func _spawn_group() -> void:
	var graves := _get_available_graves()
	if graves.is_empty():
		spawn_countdown = _next_spawn_interval()
		return
	var is_final := current_wave == TOTAL_WAVES
	var phase := clampi((current_wave - 1) * 6 / 12, 0, 5)
	var zombie_count := 1
	var count_hit := rng.randi_range(0, 99)
	if is_final:
		zombie_count = 20
	elif count_hit < TRIPLE_CHANCE[phase]:
		zombie_count = 3
	elif count_hit < TRIPLE_CHANCE[phase] + DOUBLE_CHANCE[phase]:
		zombie_count = 2

	var zombie_id := &"normal_zombie"
	var type_hit := rng.randi_range(0, 99)
	if type_hit < BUCKET_CHANCE[phase] and zombie_count < 3:
		zombie_id = &"buckethead_zombie"
	elif type_hit < BUCKET_CHANCE[phase] + CONE_CHANCE[phase]:
		zombie_id = &"conehead_zombie"

	for ignored in mini(zombie_count, graves.size()):
		var grave: Tombstone = graves.pop_at(rng.randi_range(0, graves.size() - 1))
		var selected_id: StringName = zombie_id
		if is_final:
			selected_id = &"conehead_zombie" if rng.randi_range(0, 1) == 0 \
				else &"buckethead_zombie"
		_spawn_zombie(selected_id, grave, 2.0 if is_final else _maximum_speed())

	if is_final:
		wave_countdown = 0.0
		spawn_countdown = 0.0
	else:
		spawn_countdown = _next_spawn_interval()


func _spawn_zombie(zombie_id: StringName, grave: Tombstone, maximum_speed: float) -> void:
	var zombie := Global.entity_registry.create(zombie_id, &"classic") as Zombie
	if zombie == null:
		return
	var zombie_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var grave_position_comp := Component.require_comp(grave, Position3DComponent) as Position3DComponent
	zombie_position_comp.position_3d = grave_position_comp.position_3d
	var rising_comp := GraveRisingComponent.new()
	rising_comp.initialize({
		"duration": RISE_DURATION,
		"rise_portion": 1.0,
		"rise_effect_id": &"whack_zombie_rise",
		"rise_sfx_id": &"dirt_rise",
	})
	zombie.add_child(rising_comp)
	_zombie_ids[zombie.ensure_persistent_id()] = true
	board.add_entity(zombie)
	zombie.place()
	var movement := Component.get_comp(zombie, NormalZombieMovementComponent) \
		as NormalZombieMovementComponent
	if movement:
		# 原版根位移：随机 mVelX × 100 tick/秒 × (47/100) / 80 px/格。
		movement.speed = rng.randf_range(0.5, maximum_speed) * 47.0 / 80.0


func _maximum_speed() -> float:
	var progress := clampf(float(current_wave - 1) / 11.0, 0.0, 1.0)
	return lerpf(1.0, 3.0, progress * progress)


func _next_spawn_interval() -> float:
	var progress := clampf(float(current_wave - 1) / 11.0, 0.0, 1.0)
	return rng.randf_range(lerpf(1.0, 0.3, progress), lerpf(2.0, 0.6, progress))


func _get_available_graves() -> Array[Tombstone]:
	var result: Array[Tombstone] = []
	for grave in board.get_tombstones():
		var plant := board.get_plant(grave.grid_coord, &"main")
		if plant == null or plant.entity_id != &"grave_buster":
			result.append(grave)
	return result


func _add_graves(count: int, reveal_immediately: bool) -> void:
	var candidates: Array[Vector2i] = []
	var weights: Array[float] = []
	for column in range(GRAVE_COLUMNS.x, mini(GRAVE_COLUMNS.y, board.get_grid_columns() - 1) + 1):
		for row in board.get_grid_rows():
			var coord := Vector2i(column, row)
			if not board.can_place_tombstone_at(coord) or board.get_tombstone_at(coord):
				continue
			candidates.append(coord)
			weights.append(1.0 if not board.get_plants_at(coord).is_empty() else 100000.0)
	for ignored in mini(count, candidates.size()):
		var index := _pick_weighted_index(weights)
		var coord: Vector2i = candidates.pop_at(index)
		weights.pop_at(index)
		_remove_plants_at(coord)
		_create_tombstone(coord, reveal_immediately)


func _pick_weighted_index(weights: Array[float]) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	var hit := rng.randf() * total
	for index in weights.size():
		hit -= weights[index]
		if hit <= 0.0:
			return index
	return weights.size() - 1


func _remove_plants_at(coord: Vector2i) -> void:
	for plant in board.get_plants_at(coord):
		board.remove_plant_entity(plant)
		plant.queue_free()


func _create_tombstone(coord: Vector2i, reveal_immediately: bool) -> void:
	var tombstone := Global.entity_registry.create(&"tombstone", &"classic") as Tombstone
	if tombstone == null:
		return
	tombstone.configure(coord, false, rng.randi_range(0, 19),
		rng.randf_range(0.0, Tombstone.MAX_RANDOM_DELAY))
	var position_comp := Component.require_comp(tombstone, Position3DComponent) as Position3DComponent
	position_comp.position_3d = board.coord_grid_to_3d(coord.x, coord.y)
	board.add_entity(tombstone)
	if reveal_immediately:
		_connect_tombstone_rise(tombstone)
		tombstone.begin_rise()


func _connect_tombstone_rise(tombstone: Tombstone) -> void:
	var callback := _on_tombstone_rise_started.bind(tombstone)
	if not tombstone.rise_started.is_connected(callback):
		tombstone.rise_started.connect(callback)


func _on_tombstone_rise_started(tombstone: Tombstone) -> void:
	Global.audio_manager.play_sfx(&"dirt_rise")
	var effect := Global.entity_registry.create(&"tombstone_rise", &"classic") as TombstoneRise
	board.add_effect(effect, tombstone.global_position)


func _find_hit_zombie(circle_center: Vector2) -> Zombie:
	var top_zombie: Zombie
	# 屏幕点击沿 Y/Z 有多种投影解，先按横向窄柱查询，再保留投影圆与矩形细筛。
	var shape := BoxShape3D.new()
	var world_x := board.coord_2d_to_3d_in_xoz(circle_center - board.coord_3d_to_2d(Vector3.ZERO)).x
	shape.size = Vector3(board.coord_2d_x_to_3d_x(HIT_RADIUS * 2.0), 200.0, 200.0)
	for geometry_comp in board.intersect(shape, Vector3(world_x, 0.0, 0.0)):
		var zombie := geometry_comp.get_parent() as Zombie
		if zombie == null or not GameplayQuery.is_alive(zombie) or GameplayQuery.is_dying(zombie) \
				or zombie.is_queued_for_deletion():
			continue
		var hit_rect := _get_zombie_hit_rect(zombie)
		if not _circle_overlaps_rect(circle_center, HIT_RADIUS, hit_rect):
			continue
		if top_zombie == null or zombie.z_index > top_zombie.z_index \
				or (zombie.z_index == top_zombie.z_index and zombie.get_index() > top_zombie.get_index()):
			top_zombie = zombie
	return top_zombie


func _get_zombie_hit_rect(zombie: Zombie) -> Rect2:
	var geometry_comp := Component.require_comp(zombie, GeometryComponent) as GeometryComponent
	var center := board.coord_3d_to_2d(geometry_comp.get_center_3d())
	if geometry_comp is BoxGeometryComponent:
		var half := (geometry_comp as BoxGeometryComponent).half_extents
		var horizontal := board.coord_3d_to_2d(geometry_comp.get_center_3d() + Vector3(half.x, 0, 0))
		var vertical := board.coord_3d_to_2d(geometry_comp.get_center_3d() + Vector3(0, 0, half.z))
		var size := Vector2(absf(horizontal.x - center.x) * 2.0,
			absf(vertical.y - center.y) * 2.0)
		return Rect2(center - size * 0.5, size)
	if geometry_comp is SphereGeometryComponent:
		var radius := (geometry_comp as SphereGeometryComponent).radius * 80.0
		return Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	return Rect2(center - Vector2(21.0, 57.5), Vector2(42.0, 115.0))


func _circle_overlaps_rect(center: Vector2, radius: float, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(center.x, rect.position.x, rect.end.x),
		clampf(center.y, rect.position.y, rect.end.y),
	)
	return center.distance_squared_to(closest) <= radius * radius


func _get_active_helmet(zombie: Zombie) -> ZombieArmorComponent:
	for child in zombie.get_children():
		var armor_comp := child as ZombieArmorComponent
		if armor_comp and armor_comp.armor_layer != &"front_shield" and armor_comp.can_absorb_damage({}):
			return armor_comp
	return null


func _has_zombie_reached_house() -> bool:
	for entity in board.get_entities(&"zombie"):
		var zombie := entity as Zombie
		if zombie == null or not _zombie_ids.has(zombie.ensure_persistent_id()):
			continue
		var position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
		if position_comp and position_comp.position_3d.x < -0.5:
			return true
	return false


func _try_complete() -> void:
	if _completion_emitted:
		return
	for entity in board.get_entities(&"zombie"):
		var zombie := entity as Zombie
		if zombie and zombie.faction == Character.Faction.Zombie \
				and not zombie.is_queued_for_deletion():
			return
	_completion_emitted = true
	stop()
	completed.emit()
