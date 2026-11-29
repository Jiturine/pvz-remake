class_name ZombossComponent extends Component
## 僵王独立的动作决策、召唤和棋盘攻击等功能组件

const _SUMMON_IDS: Array[StringName] = [
	&"conehead_zombie",
	&"buckethead_zombie",
	&"football_zombie",
	&"pole_vaulting_zombie",
	&"jack_in_the_box_zombie",
	&"ladder_zombie",
	&"zomboni",
	&"catapult_zombie",
	&"pogo_zombie",
	&"newspaper_zombie",
	&"screen_door_zombie",
	&"gargantuar",
]

## 初次入场与房车落地后重置的召唤、低头冷却（秒）
var summon_delay := 5.0
var head_delay := 50.0

## 房车落地后，按损伤阶段启用的踩踏和蹦极冷却（秒）
var stomp_delay := 40.0
var bungee_delay := 65.0

## 低头后等待吐球、吐球后等待抬头的时间（秒）
var before_spit_wait := 5.0
var after_spit_wait := 3.0

# 正式战斗累计时间，决定召唤候选。
var battle_time := 0.0
# 距离下次召唤的逻辑秒数。
var summon_time_left := 5.0
# 距离下次低头的逻辑秒数。
var head_time_left := 50.0
# 踩踏倒计时；负数表示该阶段未启用。
var stomp_time_left := -1.0
# 蹦极倒计时；负数表示该阶段未启用。
var bungee_time_left := -1.0
# 当前待机阶段的剩余时间。
var wait_time_left := 0.0
# 生命损伤对应的行为阶段。
var damage_stage := 0
# 房车或蹦极选择的首列。
var target_column := 0
# 本轮低头是否已经完成吐球。
var has_spat := false
# 当前动作的接触事件是否已经执行。
var contact_applied := false
# 本轮吐球选择的元素。
var fire_ball := false
# 当前存活冰火球的实例关系。
var _ball: ZombossBall
# 本轮召唤的蹦极实例关系。
var _bungees: Array[Zombie] = []
# 动作选择的可存档随机序列。
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	var boss := get_parent() as Zomboss
	boss.entered.connect(_on_enter_end)
	boss.spawn_contact.connect(_spawn)
	boss.stomp_contact.connect(_stomp)
	boss.rv_landed.connect(_land_rv)
	boss.bungees_released.connect(_release_bungees)
	boss.spit_contact.connect(_spit)
	boss.spit_effect_triggered.connect(_spit_effect)
	boss.action_finished.connect(_finish_action)
	boss.death_started.connect(_on_death_started)
	boss.enter_thump.connect(_on_enter_thump)
	boss.cold_clear_requested.connect(_clear_cold)
	boss.placement_finished.connect(_on_placed)
	if not boss.is_restoring:
		_rng.seed = randi()

func _process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var boss := get_parent() as Zomboss
	if not enabled or board == null or boss.is_idle or not GameplayQuery.is_alive(boss):
		return
	if not Global.game.is_battle_running(board):
		return
	battle_time += delta
	var statuses_comp := Component.require_comp(boss, StatusComponent) as StatusComponent
	if statuses_comp.has_status(&"vanilla:frozen"):
		return
	summon_time_left = maxf(summon_time_left - delta, 0.0)
	head_time_left = maxf(head_time_left - delta, 0.0)
	if stomp_time_left >= 0.0:
		stomp_time_left = maxf(stomp_time_left - delta, 0.0)
	if bungee_time_left >= 0.0:
		bungee_time_left = maxf(bungee_time_left - delta, 0.0)
	wait_time_left = maxf(wait_time_left - delta, 0.0)
	if boss.animation_state == Zomboss.AnimationState.BungeeEnter and contact_applied:
		if _bungees.all(func(zombie:
			Zombie) -> bool:
			if not is_instance_valid(zombie) or not GameplayQuery.is_alive(zombie):
				return true
			return (Component.require_comp(zombie, BungeeZombieComponent) as BungeeZombieComponent).phase == BungeeZombieComponent.Phase.Raise
		):
			_set_action(Zomboss.AnimationState.BungeeLeave)
		return
	if wait_time_left > 0.0:
		return
	if boss.animation_state == Zomboss.AnimationState.HeadIdle:
		if has_spat:
			_set_action(Zomboss.AnimationState.HeadLeave)
		else:
			if is_instance_valid(_ball):
				_ball.queue_free()
			boss.animation_row = _rng.randi_range(0, board.get_grid_rows() - 1)
			fire_ball = _rng.randi_range(0, 1) == 0
			boss.set_ball_fire(fire_ball)
			_set_action(Zomboss.AnimationState.HeadAttack)
		return
	if boss.animation_state != Zomboss.AnimationState.Idle:
		return
	var health_comp := Component.require_comp(boss, ZombossHealthComponent) as ZombossHealthComponent
	var stage := health_comp.get_damage_stage()
	if stage != damage_stage:
		damage_stage = stage
		if stage == 1:
			_begin_bungees()
		else:
			_begin_rv()
	elif stomp_time_left == 0.0:
		var rows: Array[int] = []
		for row in range(board.get_grid_rows() - 1):
			for col in range(5, board.get_grid_columns()):
				if not board.get_plants_at(Vector2i(col, row)).is_empty() or not board.get_plants_at(Vector2i(col, row + 1)).is_empty():
					rows.append(row)
					break
		stomp_time_left = _rng.randf_range(55.0, 65.0)
		if not rows.is_empty():
			boss.animation_row = rows[_rng.randi_range(0, rows.size() - 1)]
			_set_action(Zomboss.AnimationState.Stomp)
	elif bungee_time_left == 0.0:
		if _rng.randi_range(0, 3) == 0:
			bungee_time_left = _rng.randf_range(40.0, 50.0)
			_begin_rv()
		else:
			_begin_bungees()
	elif head_time_left == 0.0:
		head_time_left = _rng.randf_range(40.0, 50.0)
		has_spat = false
		_set_action(Zomboss.AnimationState.HeadEnter)
	elif summon_time_left == 0.0:
		summon_time_left = _rng.randf_range(4.5 - damage_stage, 5.5 - damage_stage) if damage_stage < 2 else _rng.randf_range(1.5, 2.5)
		boss.animation_row = _rng.randi_range(0, board.get_grid_rows() - 1)
		_set_action(Zomboss.AnimationState.Spawn)
	else:
		wait_time_left = _rng.randf_range(1.0, 2.0)

func initialize(data: Dictionary) -> void:
	summon_delay = data.get("summon_delay", summon_delay)
	head_delay = data.get("head_delay", head_delay)
	stomp_delay = data.get("stomp_delay", stomp_delay)
	bungee_delay = data.get("bungee_delay", bungee_delay)
	before_spit_wait = data.get("before_spit_wait", before_spit_wait)
	after_spit_wait = data.get("after_spit_wait", after_spit_wait)
	summon_time_left = summon_delay
	head_time_left = head_delay

func save() -> Dictionary:
	var followers: Array[int] = []
	for zombie in _bungees:
		if is_instance_valid(zombie):
			followers.append(zombie.ensure_persistent_id())
	return {"summon_delay": summon_delay, "head_delay": head_delay,
		"stomp_delay": stomp_delay, "bungee_delay": bungee_delay,
		"before_spit_wait": before_spit_wait, "after_spit_wait": after_spit_wait,
		"battle_time": battle_time, "summon_time_left": summon_time_left, "head_time_left": head_time_left,
		"stomp_time_left": stomp_time_left, "bungee_time_left": bungee_time_left, "wait_time_left": wait_time_left,
		"damage_stage": damage_stage, "target_column": target_column, "has_spat": has_spat,
		"contact_applied": contact_applied, "fire_ball": fire_ball,
		"rng_seed": _rng.seed, "rng_state": _rng.state, "bungee_ids": followers,
		"ball_id": _ball.ensure_persistent_id() if is_instance_valid(_ball) else 0}

## 所有实体恢复后重新关联冰火球与蹦极，保持原来的动作阶段。
func restore(data: Dictionary) -> void:
	summon_delay = data["summon_delay"]
	head_delay = data["head_delay"]
	stomp_delay = data["stomp_delay"]
	bungee_delay = data["bungee_delay"]
	before_spit_wait = data["before_spit_wait"]
	after_spit_wait = data["after_spit_wait"]
	battle_time = data.get("battle_time", 0.0)
	summon_time_left = data.get("summon_time_left", 5.0)
	head_time_left = data.get("head_time_left", 50.0)
	stomp_time_left = data.get("stomp_time_left", -1.0)
	bungee_time_left = data.get("bungee_time_left", -1.0)
	wait_time_left = data.get("wait_time_left", 0.0)
	damage_stage = data.get("damage_stage", 0)
	target_column = data.get("target_column", 0)
	has_spat = data.get("has_spat", false)
	contact_applied = data.get("contact_applied", false)
	fire_ball = data.get("fire_ball", false)
	_rng.seed = data.get("rng_seed", 0)
	_rng.state = data.get("rng_state", _rng.state)
	add_post_restore(func(context: RestoreContext) -> void:
		_bungees.clear()
		_ball = context.find_entity(data.get("ball_id", 0)) as ZombossBall
		for id in data.get("bungee_ids", []):
			var zombie := context.find_entity(id) as Zombie
			if zombie:
				_bungees.append(zombie)
	)

## 建立三维战斗锚点与易伤范围，二维板面仍固定在场地原点。
func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	var boss := get_parent() as Zomboss
	var position_comp := Component.require_comp(boss, Position3DComponent) as Position3DComponent
	var geometry_comp := Component.require_comp(boss, BoxGeometryComponent) as BoxGeometryComponent
	# 机甲二维根节点固定在场地原点；三维锚点只描述战斗中的位置。
	position_comp.sync_visual_position = false
	boss.position = Vector2.ZERO
	if not boss.is_restoring:
		position_comp.position_3d = board.coord_grid_to_3d(8, board.get_grid_rows() / 2)
	boss.body.z_as_relative = false
	boss.body.z_index = 2000
	# 原版430px矩形跨越五行，已由y深度表达，不能再次当成z高度。
	geometry_comp.half_extents.z = 110.0 / 160.0
	geometry_comp.offset_3d.z = geometry_comp.half_extents.z
	# 原版头部横向范围700..790，以资源板面原点校正到本项目场地。
	var screen_origin := board.coord_3d_to_2d(Vector3.ZERO)
	geometry_comp.offset_3d.x = board.coord_2d_x_to_3d_x(745.0 + boss.body_correct.position.x - screen_origin.x) - position_comp.position_3d.x
	var first_row := board.coord_grid_to_3d(8, 0).y
	var last_row := board.coord_grid_to_3d(8, board.get_grid_rows() - 1).y
	geometry_comp.offset_3d.y = (first_row + last_row) / 2.0 - position_comp.position_3d.y
	geometry_comp.half_extents.y = (last_row - first_row) / 2.0 + 0.5
	(geometry_comp.shape as BoxShape3D).size = geometry_comp.half_extents * 2.0
	geometry_comp.set_blocked(&"boss_head_hidden", not is_head_exposed())
	boss.update_animation_offsets()

# 正常放置启动入场，读档保留已恢复的动作。
func _on_placed() -> void:
	var boss := get_parent() as Zomboss
	if boss.is_restoring:
		return
	boss.is_idle = false
	_set_action(Zomboss.AnimationState.Enter)
	boss.begin_enter_visual()

## 露头期间的受伤和状态接受资格属于战斗阶段。
func is_head_exposed() -> bool:
	return (get_parent() as Zomboss).animation_state in [Zomboss.AnimationState.HeadIdle, Zomboss.AnimationState.HeadAttack]

func _can_apply_contact(state: Zomboss.AnimationState) -> bool:
	var board := (get_parent() as Entity).context as Board
	var boss := get_parent() as Zomboss
	return enabled and board != null \
		and not contact_applied and GameplayQuery.is_alive(boss) \
		and boss.animation_state == state and boss.get_current_animation_info().delta > 0.0

func _on_enter_end() -> void:
	if _can_apply_contact(Zomboss.AnimationState.Enter):
		_idle()

func _set_action(state: Zomboss.AnimationState) -> void:
	contact_applied = false
	var boss := get_parent() as Zomboss
	if state in [Zomboss.AnimationState.Spawn, Zomboss.AnimationState.Stomp, Zomboss.AnimationState.DropRV, Zomboss.AnimationState.BungeeEnter]:
		_clear_cold()
	boss.animation_state = state
	(Component.require_comp(boss, GeometryComponent) as GeometryComponent).set_blocked(&"boss_head_hidden", not is_head_exposed())
	if state not in [Zomboss.AnimationState.Idle, Zomboss.AnimationState.HeadIdle]:
		Global.audio_manager.play_sfx(&"boss_hydraulic")

func _idle() -> void:
	if not GameplayQuery.is_alive(get_parent() as Zomboss):
		return
	_set_action(Zomboss.AnimationState.Idle)
	wait_time_left = _rng.randf_range(1.0, 2.0)

func _finish_action(state: Zomboss.AnimationState) -> void:
	if not enabled or not GameplayQuery.is_alive(get_parent() as Zomboss) or (get_parent() as Zomboss).get_current_animation_info().delta <= 0.0:
		return
	match state:
		Zomboss.AnimationState.HeadEnter:
			_set_action(Zomboss.AnimationState.HeadIdle)
			wait_time_left = before_spit_wait
		Zomboss.AnimationState.HeadAttack:
			has_spat = true
			_set_action(Zomboss.AnimationState.HeadIdle)
			wait_time_left = after_spit_wait
		Zomboss.AnimationState.BungeeEnter:
			pass # 手臂保持在场，待蹦极完成后再抬起。
		_:
			_idle()

func _row_position(x: float, row: int) -> Vector3:
	var board := (get_parent() as Entity).context as Board
	var pos := board.coord_grid_to_3d(0, row)
	pos.x = x
	pos.z = board.get_ground_z(pos)
	return pos

func _spawn() -> void:
	var board := (get_parent() as Entity).context as Board
	if not _can_apply_contact(Zomboss.AnimationState.Spawn):
		return
	contact_applied = true
	var boss := get_parent() as Zomboss
	var id := &"normal_zombie" if battle_time < 35.0 else (&"conehead_zombie" if battle_time < 80.0 else &"buckethead_zombie")
	if battle_time >= 125.0 and not board.is_water_row(boss.animation_row):
		id = _SUMMON_IDS[_rng.randi_range(0, _SUMMON_IDS.size() - (2 if boss.animation_row == 0 else 1))]
	var zombie := Global.entity_registry.create(id, &"classic") as Zombie
	zombie.faction = boss.faction
	zombie.is_idle = false

	var pos_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var correction := zombie.body.get_node("BodyCorrect") as Node2D
	pos_comp.position_3d = _row_position((600.0 - 35.0 - correction.position.x) / 80.0, boss.animation_row)
	pos_comp.shadow_surface_z = pos_comp.position_3d.z
	board.add_entity(zombie)
	zombie.place()

func _squish_rect(col: int, row: int, width: int, height: int, sound: StringName = &"gargantuar_thump") -> void:
	var board := (get_parent() as Entity).context as Board
	for x in range(col, mini(col + width, board.get_grid_columns())):
		for y in range(row, mini(row + height, board.get_grid_rows())):
			for plant in board.get_plants_at(Vector2i(x, y)).duplicate():
				(Component.require_comp(plant, HealthComponent) as HealthComponent).squish(get_parent())
	Global.audio_manager.play_sfx(sound)

func _stomp() -> void:
	var board := (get_parent() as Entity).context as Board
	if not _can_apply_contact(Zomboss.AnimationState.Stomp):
		return
	contact_applied = true
	_squish_rect(5, (get_parent() as Zomboss).animation_row, board.get_grid_columns() - 5, 2)
	board.camera.shake(Vector2(1, 4), 0.12)

func _begin_rv() -> void:
	var board := (get_parent() as Entity).context as Board
	(get_parent() as Zomboss).animation_row = _rng.randi_range(0, board.get_grid_rows() - 2)
	target_column = _rng.randi_range(0, 2)
	var landing := board.coord_3d_to_2d(board.coord_grid_to_3d(target_column, (get_parent() as Zomboss).animation_row))
	(get_parent() as Zomboss).set_back_arm_offset(landing - Vector2(340.0, 323.0))
	_set_action(Zomboss.AnimationState.DropRV)

func _land_rv() -> void:
	if not _can_apply_contact(Zomboss.AnimationState.DropRV):
		return
	contact_applied = true
	_squish_rect(target_column, (get_parent() as Zomboss).animation_row, 3, 2, &"rvthrow")
	((get_parent() as Entity).context as Board).camera.shake(Vector2(1, 2), 0.12)
	summon_time_left = summon_delay
	head_time_left = head_delay
	if damage_stage >= 1:
		stomp_time_left = stomp_delay
	if damage_stage >= 2:
		bungee_time_left = bungee_delay

func _begin_bungees() -> void:
	var board := (get_parent() as Entity).context as Board
	bungee_time_left = _rng.randf_range(40.0, 50.0)
	target_column = _rng.randi_range(0, 2)
	_bungees.clear()
	# 原版后手臂组23px的校准仅影响表现，不改变蹦极的行/列落点。
	var delta := board.coord_grid_to_2d(target_column, 0) - board.coord_grid_to_2d(0, 0)
	(get_parent() as Zomboss).set_back_arm_offset(Vector2(delta.x - 23.0, 0.0))
	_set_action(Zomboss.AnimationState.BungeeEnter)

func _release_bungees() -> void:
	var board := (get_parent() as Entity).context as Board
	if not _can_apply_contact(Zomboss.AnimationState.BungeeEnter):
		return
	contact_applied = true
	for index in 3:
		var zombie := ZombieSpawner.spawn_bungee_in_column(board, target_column + index, (get_parent() as Zomboss).body_correct.global_position.y + 30.0)
		if zombie == null:
			continue
		_bungees.append(zombie)

func _spit() -> void:
	var board := (get_parent() as Entity).context as Board
	if not _can_apply_contact(Zomboss.AnimationState.HeadAttack):
		return
	contact_applied = true
	var boss := get_parent() as Zomboss
	_ball = Global.entity_registry.create(&"zomboss_fireball" if fire_ball else &"zomboss_iceball", &"classic") as ZombossBall
	var position_comp := Component.require_comp(_ball, Position3DComponent) as Position3DComponent
	position_comp.position_3d = _row_position((530.0 - 35.0) / 80.0, boss.animation_row)
	board.add_entity(_ball)
	Global.audio_manager.play_sfx(&"boss_boulder")

func _spit_effect() -> void:
	var board := (get_parent() as Entity).context as Board
	if not _can_apply_contact(Zomboss.AnimationState.HeadAttack):
		return
	var boss := get_parent() as Zomboss
	var effect := Global.entity_registry.create(&"boss_spit_fire" if fire_ball else &"boss_spit_ice")
	board.add_effect(effect, boss.get_mouth_effect_position())

func _clear_cold() -> void:
	var statuses_comp := Component.require_comp(get_parent(), StatusComponent) as StatusComponent
	statuses_comp.remove_status(&"vanilla:frozen")
	statuses_comp.remove_status(&"vanilla:chilled")

func _on_death_started() -> void:
	_clear_cold()
	var board := (get_parent() as Entity).context as Board
	var boss := get_parent() as Zomboss
	var effect := Global.entity_registry.create(&"boss_explosion") as BossExplosion
	board.add_effect(effect, boss.driver.global_position)
	board.camera.flash_screen(0.5, Color(1, randf_range(0.5, 1.0), 0.1, 0.2), Color(1, 0.75, 0.1, 0))
	Global.audio_manager.play_sfx(&"boss_explosion")
	Global.audio_manager.play_sfx(&"gargantuar_death")

func _on_enter_thump() -> void:
	var board := (get_parent() as Entity).context as Board
	board.camera.shake(Vector2(1, 4), 0.12)
