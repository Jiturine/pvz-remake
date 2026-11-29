class_name Adventure0509 extends AdventureLevel
## 冒险模式 5-9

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
	var dropped := drop_note_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(50, 3.0, false)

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
