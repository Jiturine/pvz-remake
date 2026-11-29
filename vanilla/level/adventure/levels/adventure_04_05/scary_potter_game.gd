class_name ScaryPotterGame extends RefCounted
## 砸罐子的控制逻辑

## 当前阶段的罐子和敌对僵尸全部清空时发出
signal stage_cleared(stage_index: int, reward_origin: Vector2)

## 玩家点击罐中掉落的一次性种子包时发出
signal seed_packet_picked(packet: DroppedCard)

## 任意花瓶完成破碎并释放内容时发出
signal pot_opened

## 罐中僵尸生成后触发
signal zombie_spawned(zombie: Zombie)

const HAMMER_SCENE := preload("res://vanilla/global/shared_content/hammer/hammer.tscn")

const STAGES := [
	{
		"first_col": 6,
		"leaf_count": 0,
		"seeds": {&"peashooter": 5, &"squash": 5},
		"zombies": {&"normal_zombie": 4, &"buckethead_zombie": 1},
	},
	{
		"first_col": 5,
		"leaf_count": 2,
		"seeds": {&"peashooter": 4, &"snow_pea": 5, &"squash": 4},
		"zombies": {
			&"normal_zombie": 5,
			&"buckethead_zombie": 1,
			&"football_zombie": 1,
		},
	},
	{
		"first_col": 4,
		"leaf_count": 3,
		"seeds": {&"peashooter": 5, &"snow_pea": 5, &"hypno_shroom": 5},
		"zombies": {
			&"normal_zombie": 6,
			&"buckethead_zombie": 2,
			&"dancing_zombie": 1,
			&"jack_in_the_box_zombie": 1,
		},
	},
]

var _owner_ref: WeakRef
var _level: AdventureLevel:
	get:
		return _owner_ref.get_ref() as AdventureLevel
var _board: Board
var _last_action_origin := Vector2.ZERO
var _stage_index := 0
var _waiting_for_transition := false

var _active_hammer: Hammer
var _hammered_pot: ScaryPot


func _init(p_level: AdventureLevel) -> void:
	_owner_ref = weakref(p_level)
	_board = p_level.board
	_last_action_origin = _board.coord_3d_to_2d(_board.coord_grid_to_3d(7, 2))
	if not _level.planting.blockers.has(is_planting_blocked):
		_level.planting.blockers.append(is_planting_blocked)

## 创建第一阶段罐子并开始完成判定。
func initialize_new_game() -> void:
	_stage_index = 0
	_waiting_for_transition = false
	_populate_stage()
	_resume_packet_signals()


## 恢复存档后重新连接运行时信号。
func resume() -> void:
	_waiting_for_transition = false
	_resume_packet_signals()
	for pot in _get_pots():
		pot.opening = false
		_connect_pot_signals(pot)


## 每帧检查当前阶段是否已经没有罐子和敌对僵尸。
func update(_delta: float) -> void:
	var can_interact := Global.game.is_battle_running(_board) and not _waiting_for_transition \
		and _active_hammer == null and not _level.ui.is_plant_placement_active()
	for pot in _get_pots():
		var button := pot.get_node("InteractionButton") as Button
		button.visible = can_interact and not pot.opening
		pot.set_highlighted(button.visible and button.is_hovered())
	if _waiting_for_transition or _active_hammer != null:
		return
	if not _get_pots().is_empty() or _has_enemy_zombies():
		return
	_waiting_for_transition = true
	stage_cleared.emit(_stage_index, _last_action_position())


## 尝试对指定格子的罐子播放一次锤击动画。
func strike(coord: Vector2i) -> bool:
	if _waiting_for_transition or _active_hammer != null:
		return false
	var pot := get_pot_at(coord)
	if pot == null or pot.opening:
		return false
	pot.opening = true
	pot.set_highlighted(false)
	_hammered_pot = pot
	_active_hammer = HAMMER_SCENE.instantiate() as Hammer
	_board.effects_node.add_child(_active_hammer)
	_active_hammer.global_position = pot.get_hammer_position()
	_active_hammer.z_index = 500
	_active_hammer.open_pot.connect(_on_hammer_open_pot, CONNECT_ONE_SHOT)
	_active_hammer.play_open_pot()
	Global.audio_manager.play_sfx(&"hammer_swing")
	return true


## 小丑爆炸时直接打开爆炸格周围 3×3 范围内的所有罐子。
func open_pots_near(explosion_origin: Vector3) -> void:
	var center := _board.coord_2d_to_grid(_board.coord_3d_to_2d(explosion_origin))
	var pots := _get_pots()
	for pot in pots:
		if absi(pot.grid_coord.x - center.x) <= 1 \
				and absi(pot.grid_coord.y - center.y) <= 1:
			_open_pot(pot)


## 清理上一阶段单位，并创建下一阶段罐子。
func advance_stage() -> void:
	clear_stage_entities()
	_stage_index += 1
	_waiting_for_transition = false
	_populate_stage()


## 查找指定格子的罐子。
func get_pot_at(coord: Vector2i) -> ScaryPot:
	for pot in _get_pots():
		if pot.grid_coord == coord:
			return pot
	return null


## 返回目标格是否仍被未打碎的花瓶占据。
func is_planting_blocked(_plant_id: StringName, coord: Vector2i) -> bool:
	return get_pot_at(coord) != null


## 停止玩法并移除注册到关卡的种植限制。
func stop() -> void:
	_level.planting.blockers.erase(is_planting_blocked)


func _populate_stage() -> void:
	if _stage_index < 0 or _stage_index >= STAGES.size():
		return
	var stage: Dictionary = STAGES[_stage_index]
	var coords: Array[Vector2i] = []
	for col in range(int(stage["first_col"]), _board.get_grid_columns()):
		for row in _board.get_grid_rows():
			coords.append(Vector2i(col, row))
	coords.shuffle()

	var seed_pots: Array[ScaryPot] = []
	for seed_id: StringName in stage["seeds"]:
		for _count in int(stage["seeds"][seed_id]):
			seed_pots.append(_create_pot(
				coords.pop_back(), ScaryPot.ContentKind.SEED, seed_id,
			))
	for zombie_id: StringName in stage["zombies"]:
		for _count in int(stage["zombies"][zombie_id]):
			_create_pot(coords.pop_back(), ScaryPot.ContentKind.ZOMBIE, zombie_id)
	seed_pots.shuffle()
	for index in mini(int(stage["leaf_count"]), seed_pots.size()):
		seed_pots[index].set_visual_kind(ScaryPot.VisualKind.LEAF)
	# 原版每次重新布置罐子后，都可消耗一次库存放置钉耙。
	var rake := _level.get_rule(&"vanilla:scary_potter_rake") as RakeRule
	if rake != null:
		rake.place_rake(int(stage["first_col"]) - 1)


func _create_pot(
		coord: Vector2i,
		kind: ScaryPot.ContentKind,
		content_id: StringName,
) -> ScaryPot:
	var pot := Global.entity_registry.create(&"scary_pot", &"classic") \
		as ScaryPot
	if pot == null:
		push_error("ScaryPotterGame: 无法创建罐子。")
		return null
	pot.setup(coord, kind, content_id)
	var position_comp := Component.require_comp(pot, Position3DComponent) as Position3DComponent
	position_comp.position_3d = _board.coord_grid_to_3d(coord.x, coord.y)
	position_comp.shadow_surface_z = position_comp.position_3d.z
	_board.add_entity(pot)
	_connect_pot_signals(pot)
	return pot


func _on_hammer_open_pot() -> void:
	if is_instance_valid(_hammered_pot):
		_open_pot(_hammered_pot)
	if is_instance_valid(_active_hammer):
		_active_hammer.queue_free()
	_active_hammer = null
	_hammered_pot = null


func _open_pot(pot: ScaryPot) -> void:
	if not is_instance_valid(pot) or pot.is_queued_for_deletion():
		return
	var action_position := pot.global_position
	if pot.content_kind == ScaryPot.ContentKind.SEED:
		_spawn_seed_packet(pot.content_id, pot.get_content_drop_position())
	else:
		_spawn_zombie(pot.content_id, pot.grid_coord)
	_spawn_shatter(pot)
	Global.audio_manager.play_sfx(&"bonk")
	Global.audio_manager.play_sfx(&"vase_breaking")
	_last_action_origin = action_position
	pot.queue_free()
	pot_opened.emit()


func _spawn_seed_packet(card_id: StringName, origin: Vector2) -> void:
	var packet := Global.entity_registry.create(&"dropped_card", &"classic") \
		as DroppedCard
	if packet == null:
		return
	packet.setup(card_id)
	_board.add_entity(packet)
	(Component.require_comp(packet, DroppedCardMovementComponent) \
		as DroppedCardMovementComponent).create_from_plant(origin)
	packet.picked_up.connect(_on_seed_packet_picked.bind(packet))


func _spawn_zombie(zombie_id: StringName, coord: Vector2i) -> void:
	var zombie := Global.entity_registry.create(zombie_id, &"classic") as Zombie
	if zombie == null:
		return
	zombie.faction = Character.Faction.Zombie

	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.position_3d = _board.coord_grid_to_3d(coord.x, coord.y)
	position_comp.shadow_surface_z = position_comp.position_3d.z
	_board.add_entity(zombie)
	zombie.place()
	zombie_spawned.emit(zombie)


func _spawn_shatter(pot: ScaryPot) -> void:
	var effect := Global.entity_registry.create(&"vase_shatter", &"classic") as VaseShatter
	effect.image_row = pot.visual_kind
	var origin := pot.get_shatter_position()
	var position_comp := Component.require_comp(pot, Position3DComponent) as Position3DComponent
	var ground_point := position_comp.position_3d
	ground_point.z = _board.get_ground_z(ground_point)
	effect.ground_y = _board.coord_3d_to_2d(ground_point).y - origin.y
	_board.add_effect(effect, origin)


func _on_seed_packet_picked(_card_id: StringName, packet: DroppedCard) -> void:
	seed_packet_picked.emit(packet)


func _resume_packet_signals() -> void:
	for entity in _board.get_entities(&"collectible"):
		var packet := entity as DroppedCard
		if packet and not packet.is_picked_up:
			packet.picked_up.connect(_on_seed_packet_picked.bind(packet))


func _get_pots() -> Array[ScaryPot]:
	var result: Array[ScaryPot] = []
	for entity in _board.get_entities(&"board_object"):
		if entity is ScaryPot and not entity.is_queued_for_deletion():
			result.append(entity as ScaryPot)
	return result


func _has_enemy_zombies() -> bool:
	for entity in _board.get_entities(&"zombie"):
		var zombie := entity as Zombie
		if zombie and zombie.faction == Character.Faction.Zombie \
				and not zombie.is_queued_for_deletion():
			return true
	return false


func clear_stage_entities() -> void:
	for category in [&"plant", &"zombie", &"collectible", &"effect"]:
		for entity in _board.get_entities(category):
			entity.queue_free()
	for pot in _get_pots():
		pot.queue_free()
	_board.clear_plant_grid()


func _last_action_position() -> Vector2:
	return _last_action_origin


## 保存阶段序号；具体罐子、僵尸、植物和卡包由统一实体存档负责。
func save() -> Dictionary:
	return {
		"last_action_origin": _last_action_origin,
		"stage_index": _stage_index,
		"waiting_for_transition": _waiting_for_transition,
	}


## 恢复阶段序号，运行时锤击会安全回到可再次点击状态。
func restore(data: Dictionary) -> void:
	_last_action_origin = data["last_action_origin"]
	_stage_index = int(data.get("stage_index", 0))
	_waiting_for_transition = bool(data.get("waiting_for_transition", false))

# 按钮只发出交互意图，开罐事务仍由玩法控制器完成。
func _connect_pot_signals(pot: ScaryPot) -> void:
	var callback := _on_pot_clicked.bind(pot)
	if not pot.body_clicked.is_connected(callback):
		pot.body_clicked.connect(callback)

func _on_pot_clicked(pot: ScaryPot) -> void:
	if Global.game.is_battle_running(_board) and not _level.ui.is_plant_placement_active():
		strike(pot.grid_coord)
