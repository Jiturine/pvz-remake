class_name Adventure0504 extends AdventureLevel
## 冒险模式 5-4

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is RoofDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	_place_initial_pots()
	await begin_zombie_preview()
	if _is_exiting(): return
	await choose_seed_cards(_validate_roof_seed_selection)
	if _is_exiting(): return
	_set_phase(Phase.Preparing)
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	begin_sun_bank_battle()
	start_standard_reward_monitor(_spawn_level_reward)

func _spawn_level_reward() -> void:
	var dropped := Global.entity_registry.create(&"dropped_watering_can", &"classic") as DroppedWateringCan
	board.add_entity(dropped)
	(Component.require_comp(dropped, DroppedItemMovementComponent) as DroppedItemMovementComponent).create_from_drop(_last_zombie_position)
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(45, 4.0)

func _place_initial_pots() -> void:
	for column in 3:
		for row in board.get_grid_rows():
			planting.preset_plant(&"flower_pot", Vector2i(column, row))

func _validate_roof_seed_selection(selected_ids: Array[StringName]) -> Dictionary:
	if &"flower_pot" in selected_ids:
		return {}
	return {
		"title": "警告", 
		"content": "你确定这关不使用花盆吗？", 
		"accept_text": "是", 
		"cancel_text": "重选"
	}

func _continue_after_reward(next_level_number: int) -> void:
	_commit_adventure_progress(next_level_number)
	quit()
	if Global.game.player_manager.current_profile.completed_tutorials.get(&"zen_garden", false):
		Global.game.level_manager.enter_level(&"adventure_05_05")
	else:
		Global.scene_manager.change_scene_with_data(&"vanilla:greenhouse", {"adventure_tutorial": true})
