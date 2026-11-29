class_name SurvivalLevel extends LawnBattleLevel
## 生存模式关卡

## 本局静态目录定义，包含场地、难度和稳定ID。
var survival_definition: SurvivalLevelDefinition:
	get:
		return definition as SurvivalLevelDefinition

## 零基轮次；普通一轮一面旗，困难与无尽一轮两面旗
var stage := 0

# 候选阵容使用独立随机流，存档恢复不重新抽取当前轮。
var _rng := RandomNumberGenerator.new()
var _all_spawned := false
var _repicking := false
var _reward_spawned := false
var _previous_cards: Dictionary = {}
var _frozen_plants: Dictionary[Plant, int] = {}

func build_config() -> LawnBattleConfig:
	return _build_round_config()

func _build_round_config() -> LawnBattleConfig:
	var result := survival_definition.battle_config.duplicate(true) as LawnBattleConfig
	var waves: SurvivalWaveRuleConfig
	for settings in result.rules:
		if settings is SurvivalWaveRuleConfig:
			waves = settings
	waves.stage = stage
	waves.endless = is_endless()
	waves.wave_num = survival_definition.waves_per_round
	waves.show_final_wave_message = _is_final_round()
	waves.flag_waves.clear()
	for wave in range(9, waves.wave_num, 10):
		waves.flag_waves.append(wave)
	waves.zombie_spawn_types = pick_zombies()
	return result

func _is_final_round() -> bool:
	return survival_definition.flag_goal > 0 and (stage + 1) * survival_definition.waves_per_round / 10 >= survival_definition.flag_goal

## 按本关声明的候选池抽取，无场景或难度字符串分支。
func pick_zombies() -> Array[StringName]:
	if stage == 0:
		return survival_definition.first_round_zombies.duplicate()
	var result: Array[StringName] = [&"normal_zombie", &"conehead_zombie"]
	if _rng.randi_range(0, 4) == 0:
		result[1] = &"newspaper_zombie"
	var candidates: Array[StringName] = []
	for id in survival_definition.candidate_pool:
		if id not in result:
			candidates.append(id)
	for ignored in mini(stage + 1, mini(9, candidates.size())):
		result.append(candidates.pop_at(_rng.randi_range(0, candidates.size() - 1)))
	return result

func can_save_progress() -> bool:
	# 首轮开始战斗后才允许保存，轮间重选可以恢复选卡流程。
	return super.can_save_progress() and (_repicking or phase in [Phase.Playing, Phase.RewardPending])

func save() -> Dictionary:
	var data := super.save()
	if data.is_empty(): return {}
	var plant_modes := {}
	for plant in _frozen_plants:
		if is_instance_valid(plant) and not plant.is_queued_for_deletion():
			plant_modes[plant.ensure_persistent_id()] = _frozen_plants[plant]
	data["survival_plant_process_modes"] = plant_modes
	data.merge({"survival_stage": stage, "survival_all_spawned": _all_spawned, "survival_repicking": _repicking, "survival_reward_spawned": _reward_spawned, "survival_previous_cards": _previous_cards, "survival_rng_seed": _rng.seed, "survival_rng_state": _rng.state}, true)
	return data

func restore(data: Dictionary) -> void:
	stage = int(data.get("survival_stage", 0))
	_all_spawned = bool(data.get("survival_all_spawned", false))
	_repicking = bool(data.get("survival_repicking", false))
	_reward_spawned = bool(data.get("survival_reward_spawned", false))
	_previous_cards = data.get("survival_previous_cards", {})
	_rng.seed = int(data.get("survival_rng_seed", _rng.seed))
	_rng.state = int(data.get("survival_rng_state", _rng.state))
	_frozen_plants.clear()
	super.restore(data)
	if _is_exiting():
		return
	if _repicking:
		var plant_modes: Dictionary = data["survival_plant_process_modes"]
		for plant in board.get_entities(&"plant"):
			if not plant.is_queued_for_deletion() and plant_modes.has(plant.persistent_id):
				plant.process_mode = plant_modes[plant.persistent_id]
		_freeze_plants()
		var fog := get_rule(&"vanilla:fog") as FogRule
		if fog != null:
			fog.prepare_selection()

func start() -> void:
	if lifecycle != Lifecycle.Created:
		return
	set_lifecycle(Lifecycle.Active)
	var save_data := _initial_save
	_initial_save = {}
	_rng.randomize()
	var snapshot: Dictionary = save_data.get("level", {})
	# 旧版可能在首轮未选卡时写入存档，从开局重新进入选卡。
	if not snapshot.is_empty() and int(snapshot.get("survival_stage", 0)) == 0:
		var slots: Array = snapshot.get("ui", {}).get("seed_bank", {}).get("slots", [])
		if not slots.any(func(slot: Dictionary) -> bool: return not slot.is_empty()):
			snapshot = {}
	stage = int(snapshot.get("survival_stage", 0))
	var battle := build_config()
	var field := await open_battle_field(battle)
	if field == null:
		return
	_setup(field, battle)
	if _is_exiting():
		return
	var waves := get_rule(&"vanilla:waves") as WaveRule
	waves.all_waves_spawned.connect(_on_all_spawned)
	waves.wave_started.connect(_on_survival_wave_started)
	add_process_handler(_check_stage_complete)
	Global.game.main_music_playback.select_bgm(config.bgm_name)
	if snapshot.is_empty():
		for rule in rules: rule.initialize()
		run_sequence(false)
	else:
		Global.pause()
		restore(snapshot)
		if _is_exiting():
			return
		if await ui.show_continue_dialog():
			if _reward_spawned:
				_set_phase(Phase.RewardPending)
				for entity in board.get_all_entities():
					if entity is DroppedTrophy:
						entity.picked_up.connect(_on_trophy_picked_up, CONNECT_ONE_SHOT)
				Global.unpause()
			elif _repicking:
				Global.unpause()
				_activate_rules()
				ui.stop()
				run_sequence(true)
			else:
				_set_phase(Phase.Playing)
				_activate_runtime()
				Global.unpause()
		else:
			_quit_to_menu(false)


## 是否使用无尽模式的准入、价格与纪录规则。
func is_endless() -> bool:
	return survival_definition.flag_goal == 0


## 返回已经守住的旗帜数；正在进行的旗帜波不提前计入完成纪录。
func get_flags_completed() -> int:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	if waves == null:
		return stage * survival_definition.waves_per_round / 10
	var flags := stage * waves.config.wave_num / 10
	var completed_waves := waves.current_wave + 1
	if waves.config.flag_waves.has(waves.current_wave) and phase != Phase.RewardPending:
		completed_waves -= 1
	flags += maxi(0, completed_waves) / 10
	return flags


## 底部标题随旗帜数更新，与冒险关标题各自独立。
func get_level_title() -> String:
	var flags := get_flags_completed()
	return str(survival_definition.get_display_name()) + (" - %d轮完成" % flags if flags > 0 else "")


## 开场与轮间共用选卡演出；只有首轮创建防线、设置开局阳光。
func run_sequence(repick: bool) -> void:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	_repicking = repick
	if repick:
		_freeze_plants()
	_set_phase(Phase.Preview)
	zombie_preview.show()
	if not repick:
		ui.show_location_title(config.location_title)
		await wait_for(1.5)
		if _is_exiting(): return
	await board.camera.move_to_zombie(2.0)
	if _is_exiting(): return
	_set_phase(Phase.SeedSelection)
	Global.game.main_music_playback.select_bgm(&"choose_your_seeds")
	ui.show_seed_selection(get_unlocked_seed_ids(), _validate_selection, board.camera if repick else null)
	if not (await ui.choose_seed_finished):
		return
	if _is_exiting(): return
	await return_from_seed_selection()
	if _is_exiting(): return
	zombie_preview.clear()
	_set_phase(Phase.Preparing)
	if repick:
		for rule in rules:
			if not rule.has_method(&"prepare_next_round"):
				continue
			await rule.call(&"prepare_next_round")
			if _is_exiting(): return
	else:
		var graves := get_rule(&"vanilla:graves") as GraveRule
		if graves != null:
			await graves.reveal_initial_graves()
			if _is_exiting(): return
		await _run_preparation_steps()
		if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	if repick:
		_restore_card_cooldowns()
		_restore_plants()
		_repicking = false
		_set_phase(Phase.Playing)
		ui.enter_game()
		waves.config.first_wave_countdown = 6.0
		waves.first_wave_countdown_begin()
		waves.start()
	else:
		_start_game()
		_show_opening_goal()
	Global.game.main_music_playback.select_bgm(config.bgm_name)


func _show_opening_goal() -> void:
	var text := "你能顶住几波攻击？" if is_endless() \
		else "你能坚持到第%d波攻击吗？" % survival_definition.flag_goal
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {"text": text, "duration": 5.0})

# 泳池首轮没有水生植物时给出警告，重选阶段已有阵容不重复警告。
func _validate_selection(ids: Array[StringName]) -> Dictionary:
	if stage == 0 and board.has_water_rows() and not (ids.has(&"lilypad") or ids.has(&"sea_shroom") or ids.has(&"tangle_kelp")):
		return {"title": "确认选卡", "content": "你确定这关不使用任何水生植物吗？"}
	return {}

func _on_all_spawned() -> void:
	_all_spawned = true

func _on_survival_wave_started(_wave: int) -> void:
	_save_record()
	var title := Global.ui_manager.get_panel(&"level_title") as LevelTitle
	if title != null: title.set_title(get_level_title())

func _check_stage_complete(_delta: float) -> void:
	if phase != Phase.Playing or not _all_spawned or lifecycle == Lifecycle.Completed: return
	for node in board.zombies_node.get_children():
		if node is Zombie and node.placed and node.faction == Character.Faction.Zombie and GameplayQuery.is_alive(node) and not node.is_queued_for_deletion(): return
	if has_pending_spawns():
		return
	_complete_stage()


func _complete_stage() -> void:
	var waves := get_rule(&"vanilla:waves") as SurvivalWaveRule
	_set_phase(Phase.RewardPending)
	battle_achievements.check_victory()
	waves.stop()
	_save_record()
	var goal := survival_definition.flag_goal
	if not is_endless() and get_flags_completed() >= goal:
		_reward_spawned = true
		_drop_trophy()
		return
	_previous_cards = ui.save()
	for row in board.get_grid_rows():
		var road := board.get_ice_road(row)
		if road != null: road.melt(5.0)
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "更多的僵尸要来了！",
		"persistent": true,
	})
	await wait_for(5.0)
	if _is_exiting() or phase != Phase.RewardPending: return
	_set_phase(Phase.Preview)
	ui.stop()
	stage += 1
	waves.config.show_final_wave_message = _is_final_round()
	_all_spawned = false
	waves.survival_config.stage = stage
	waves.config.zombie_spawn_types = pick_zombies()
	waves.generate_waves()
	waves.first_wave_countdown_begin()
	# 对于有轮间状态的规则，调用on_round_changed
	for rule in rules:
		if rule.has_method(&"on_round_changed"):
			rule.call(&"on_round_changed")
	await run_sequence(true)

func _drop_trophy() -> void:
	var trophy := Global.entity_registry.create(&"dropped_trophy", &"classic") as DroppedTrophy
	board.add_entity(trophy)
	var origin := board.coord_grid_to_2d(board.get_grid_columns() / 2, board.get_grid_rows() / 2)
	(Component.require_comp(trophy, DroppedItemMovementComponent) as DroppedItemMovementComponent).create_from_drop(origin)
	trophy.picked_up.connect(_on_trophy_picked_up, CONNECT_ONE_SHOT)

func _on_trophy_picked_up() -> void:
	if not completion_result.is_empty(): return
	for entity in board.get_entities(&"collectible"):
		if entity is GardenLoot and not entity.is_queued_for_deletion():
			entity.collect()
	complete(&"win")
	ui.stop()
	for entity in board.get_all_entities():
		if entity is DroppedTrophy:
			await entity.pickup_animation_finished
			break
	if not _is_exiting(): _quit_to_menu(false)

func _restore_card_cooldowns() -> void:
	var bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	for card in bank.cards:
		if card == null: continue
		var card_data := card.save()
		for slot: Dictionary in _previous_cards.get("seed_bank", {}).get("slots", []):
			if slot.get("card_id", &"") == card.card_id and slot.get("imitated_card_id", &"") == card_data.get("imitated_card_id", &""):
				card.restore(slot)
				break
	_previous_cards.clear()

func _save_record() -> void:
	var profile := Global.game.player_manager.current_profile
	var flags := get_flags_completed()
	if flags <= int(profile.survival_records.get(survival_definition.id, 0)): return
	if is_endless() and flags >= 20:
		Global.game.achievement_manager.unlock(&"vanilla:immortal")
	profile.survival_records[survival_definition.id] = flags
	Global.game.player_manager.save_current_profile()


func _quit_to_menu(save_progress: bool = false) -> void:
	if save_progress and can_save_progress():
		Global.game.save_manager.save(survival_definition.id, self)
	quit()
	Global.unpause()
	Global.scene_manager.change_scene(&"survival_menu")

func quit() -> void:
	remove_process_handler(_check_stage_complete)
	_frozen_plants.clear()
	if zombie_preview != null:
		zombie_preview.clear()
	super.quit()


func _freeze_plants() -> void:
	for entity in board.get_entities(&"plant"):
		var plant := entity as Plant
		if plant != null and plant.placed and not plant.is_queued_for_deletion() and not _frozen_plants.has(plant):
			_frozen_plants[plant] = plant.process_mode
			plant.process_mode = Node.PROCESS_MODE_DISABLED


func _restore_plants() -> void:
	for plant in _frozen_plants:
		if is_instance_valid(plant):
			plant.process_mode = _frozen_plants[plant]
	_frozen_plants.clear()
