class_name Adventure0510 extends AdventureLevel
## 冒险模式 5-10

var _boss: Zomboss
var _conveyor: ConveyorBelt
var _conveyor_controller: ConveyorBeltController
# 开场音乐淡出前的音量；离开关卡也必须恢复，避免影响后续界面。
var _intro_volume_db := 0.0
var _intro_fade: Tween
var _intro_muted := false

const _DAVE_LINES: Array[String] = [
	"喔 喔，他在这里。",
	"你最好做好准备。",
	"这将会是一场大战役！",
	"听好，那么，我知道他的弱点是：",
	"你必须攻击他的胰腺！",
	"噢，不，那是不同的一只……",
	"你必须……呃……踢他的……",
	"唔……",
	"你必须按 上上下下左右……",
	"呃……",
	"等等，我想起来了！它是……",
]

func save() -> Dictionary:
	var data := super.save()
	if not data.is_empty() and is_instance_valid(_conveyor) and not _conveyor.is_queued_for_deletion():
		data["conveyor_controller"] = _conveyor_controller.save()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	planting.blockers.append(func(_id: StringName, coord: Vector2i) -> bool: return coord.x >= 8)
	for entity in board.get_entities(&"zombie"):
		if entity is Zomboss: _boss = entity
	if not _reward_spawned:
		_bind_boss()
		_conveyor = Global.ui_manager.get_panel(&"conveyor_belt") as ConveyorBelt
		_bind_conveyor_controller()
		_conveyor_controller.restore(data.get("conveyor_controller", {}))
		_setup_boss_meter()
		add_process_handler(_update_boss_battle)
	else:
		_set_phase(Phase.RewardPending)
		for entity in board.get_entities(&"zombie"):
			if entity == _boss: continue
			entity.exit_context()
			entity.process_mode = Node.PROCESS_MODE_DISABLED
		for entity in board.get_entities(&"collectible"):
			if entity is DroppedSunflowerTrophy: entity.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _setup(battle_board: Board, settings: LawnBattleConfig) -> void:
	super._setup(battle_board, settings)
	ui.configure_progress_meter({
		"wave_num": 1,
		"flag_waves": [],
		"show_zombie_avatar": false
	})

func run() -> void:
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is RoofNight: return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	# 最后一列被僵王占据，不提供种植位置
	planting.blockers.append(func(_id: StringName, coord: Vector2i) -> bool: return coord.x >= 8)
	initialize_adventure_rules()
	_place_initial_pots()
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	await _run_dave_intro()
	if _is_exiting(): return
	_set_phase(Phase.Preview)
	await wait_for(1.5)
	if _is_exiting(): return
	await board.camera.move_to_zombie(2.0)
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
	_set_phase(Phase.Preparing)
	await _run_preparation_steps()
	if _is_exiting(): return
	_boss = Global.entity_registry.create(&"zomboss", &"classic") as Zomboss
	board.add_entity(_boss)
	_boss.place()
	_bind_boss()
	await _boss.entered
	if _is_exiting(): return
	_restore_intro_volume()
	Global.game.main_music_playback.select_bgm(config.bgm_name)
	_create_conveyor()
	await ui.ready_set_plant()
	if _is_exiting(): return
	_set_phase(Phase.Playing)
	_start_conveyor()
	_activate_rules()
	add_process_handler(_update_boss_battle)

func _run_dave_intro() -> void:
	_adventure_crazy_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	board.add_child(_adventure_crazy_dave)
	_adventure_crazy_dave.enter()
	await _adventure_crazy_dave.entered
	if _is_exiting(): return
	add_input_handler(_on_dave_dialogue_input)
	for line in _DAVE_LINES:
		_adventure_crazy_dave.talk(line)
		await _dave_dialogue_advanced
		if _is_exiting(): return
	remove_input_handler(_on_dave_dialogue_input)
	_adventure_crazy_dave.get_grabbed()
	Global.audio_manager.play_sfx(&"boss_dave_scream")
	var player := Global.audio_manager.bgm_player
	_intro_volume_db = player.volume_db
	_intro_muted = true
	_intro_fade = Global.create_tween()
	_intro_fade.tween_property(player, "volume_db", -80.0, 0.5)
	await _adventure_crazy_dave.left
	if _is_exiting(): return
	_adventure_crazy_dave.queue_free()
	_adventure_crazy_dave = null

func _restore_intro_volume() -> void:
	if not _intro_muted: return
	if _intro_fade and _intro_fade.is_valid(): _intro_fade.kill()
	Global.audio_manager.bgm_player.volume_db = _intro_volume_db
	_intro_muted = false

func _place_initial_pots() -> void:
	for column in 3:
		for row in board.get_grid_rows():
			planting.preset_plant(&"flower_pot", Vector2i(column, row))

func _bind_boss() -> void:
	var boss_health_comp := Component.require_comp(_boss, ZombossHealthComponent) as ZombossHealthComponent
	boss_health_comp.keep_corpse = true
	boss_health_comp.defeated.connect(_on_boss_defeated, CONNECT_ONE_SHOT)

func _create_conveyor() -> void:
	_conveyor = Global.ui_manager.open_panel(&"conveyor_belt") as ConveyorBelt
	_conveyor.set_process(false)
	ui.enter_conveyor_game(_conveyor)
	_bind_conveyor_controller()
	_setup_boss_meter()

func _start_conveyor() -> void:
	for id in [&"cabbage_pult", &"jalapeno", &"cabbage_pult", &"ice_shroom"]:
		var card := Global.game.card_manager.create_plant_card(id, &"classic")
		card.costs_sun = false
		card.cost = 0
		_conveyor.add_card(card)
	_conveyor.set_process(true)

func _setup_boss_meter() -> void:
	ui.show_progress_meter()
	_update_health_progress()

func _on_card_requested(card: Card, index: int) -> void:
	ui.begin_external_card_placement(card, func() -> void:
		var consumed := _conveyor.remove_card(index)
		if consumed: consumed.queue_free()
	)

func _update_boss_battle(delta: float) -> void:
	if phase != Phase.Playing: return
	if _conveyor_controller: _conveyor_controller.update(delta)
	_update_health_progress()

func _update_health_progress() -> void:
	if not is_instance_valid(_boss): return
	var health_comp := Component.require_comp(_boss, HealthComponent) as HealthComponent
	var meter := Global.ui_manager.get_panel(&"progress_meter") as ProgressMeter
	if meter: meter.progress = 1.0 - float(health_comp.current_health) / health_comp.max_health

func _on_boss_defeated() -> void:
	complete(&"win")

func _begin_victory_reward() -> void:
	if _reward_spawned: return
	_reward_spawned = true
	_set_phase(Phase.RewardPending)
	remove_process_handler(_update_boss_battle)
	ui.stop()
	# 战斗结束后停住召唤物，不能让未清空的小僵尸阻止领奖或触发失败。
	for entity in board.get_entities(&"zombie"):
		if entity == _boss: continue
		entity.exit_context()
		entity.process_mode = Node.PROCESS_MODE_DISABLED
	var reward := Global.entity_registry.create(&"dropped_sunflower_trophy", &"classic") as DroppedSunflowerTrophy
	board.add_entity(reward)
	var movement_comp := Component.require_comp(reward, DroppedItemMovementComponent) as DroppedItemMovementComponent
	movement_comp.create_from_drop(board.coord_grid_to_2d(4, 2))
	reward.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward(): await show_reward_and_continue(50)

## 一周目完成独立记录，保留第50关入口，不写入会被存档截断的51。
func _continue_after_reward(_next: int) -> void:
	_commit_adventure_progress(50)
	quit()
	Global.scene_manager.change_scene(&"credits_note")

func _commit_adventure_progress(next_level_number: int) -> void:
	var profile := Global.game.player_manager.current_profile
	profile.unlocks[&"adventure_completed"] = true
	profile.finished_adventure_count = maxi(profile.finished_adventure_count, 1)
	super._commit_adventure_progress(next_level_number)
	Global.game.achievement_manager.unlock(&"vanilla:home_lawn_security")

func quit() -> void:
	_restore_intro_volume()
	super.quit()

func _bind_conveyor_controller() -> void:
	_conveyor_controller = BossConveyorBeltController.new(_conveyor, _boss)
	_conveyor.card_pressed.connect(_on_card_requested)
