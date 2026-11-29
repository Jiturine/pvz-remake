@abstract class_name ClassicLevel extends LawnBattleLevel
## 可独立运行的标准选卡战斗关卡

func start() -> void:
	if lifecycle != Lifecycle.Created:
		return
	set_lifecycle(Lifecycle.Active)
	config = (definition as LawnBattleLevelDefinition).battle_config.duplicate(true) as LawnBattleConfig
	var save_data := _initial_save
	_initial_save = {}
	var field := await open_battle_field(config)
	if field == null:
		return
	_setup(field, config)
	if _is_exiting():
		return
	if save_data.is_empty():
		Global.game.main_music_playback.select_bgm(config.bgm_name)
		for rule in rules:
			rule.initialize()
		run()
	else:
		Global.pause()
		restore(save_data["level"])
		if _is_exiting():
			return
		var confirmed := await ui.show_continue_dialog()
		if _is_exiting():
			return
		if not confirmed:
			_quit_to_menu(false)
			return
		var trophy := _find_reward_trophy()
		if trophy:
			_set_phase(Phase.RewardPending)
			trophy.picked_up.connect(_on_trophy_picked_up.bind(trophy), CONNECT_ONE_SHOT)
		else:
			_set_phase(Phase.Playing)
			_activate_runtime()
			_watch_for_victory()
		Global.unpause()

func run() -> void:
	_set_phase(Phase.Preview)
	ui.show_location_title(config.location_title)
	zombie_preview.show()
	await wait_for(1.5)
	if _is_exiting(): return
	await board.camera.move_to_zombie(2.0)
	if _is_exiting(): return
	await wait_for(0.5)
	if _is_exiting(): return

	_set_phase(Phase.SeedSelection)
	ui.show_seed_selection()
	if not (await ui.choose_seed_finished):
		return
	if _is_exiting(): return
	await return_from_seed_selection()
	if _is_exiting(): return
	zombie_preview.clear()

	_set_phase(Phase.Preparing)
	await wait_for(0.05)
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return

	_start_game()
	_watch_for_victory()


func _watch_for_victory() -> void:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	if waves:
		add_battle_process_handler(_check_victory.bind(waves))


func _check_victory(_delta: float, waves: WaveRule) -> void:
	if not waves.has_spawned_all_waves():
		return
	if has_pending_spawns():
		return
	for entity in board.get_entities(&"zombie"):
		if entity is Zombie and entity.placed and entity.faction == Character.Faction.Zombie \
				and GameplayQuery.is_alive(entity) and not GameplayQuery.is_dying(entity) \
				and not entity.is_queued_for_deletion():
			return

	_set_phase(Phase.RewardPending)
	for rule in rules:
		rule.stop()
	var trophy := Global.entity_registry.create(&"dropped_trophy", &"classic") as DroppedTrophy
	board.add_entity(trophy)
	var origin := board.coord_grid_to_2d(board.get_grid_columns() / 2, board.get_grid_rows() / 2)
	var movement_comp := Component.require_comp(trophy, DroppedItemMovementComponent) as DroppedItemMovementComponent
	movement_comp.create_from_drop(origin)
	trophy.picked_up.connect(_on_trophy_picked_up.bind(trophy), CONNECT_ONE_SHOT)


func _find_reward_trophy() -> DroppedTrophy:
	for entity in board.get_entities(&"collectible"):
		if entity is DroppedTrophy and not entity.is_queued_for_deletion() and not entity.is_picked_up:
			return entity
	return null


func _on_trophy_picked_up(trophy: DroppedTrophy) -> void:
	complete(&"win")
	ui.stop()
	await trophy.pickup_animation_finished
	if not _is_exiting():
		_quit_to_menu()
