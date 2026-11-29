class_name Adventure0501 extends AdventureLevel
## 冒险模式 5-1

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is RoofDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	_place_initial_pots()
	await show_crazy_dave_dialogue([
		"哇——！他们甚至在你的屋顶上找到条路！",
		"真是些有毅力的僵尸。",
		"考虑到你屋顶的角度，你会需要用到卷心菜的。",
		"记住这点，你会平安无事的！",
	])
	if _is_exiting(): return
	await begin_zombie_preview()
	if _is_exiting(): return
	await choose_seed_cards()
	if _is_exiting(): return
	_set_phase(Phase.Preparing)
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	begin_sun_bank_battle()
	start_standard_reward_monitor(_spawn_level_reward)

func _spawn_level_reward() -> void:
	var dropped := drop_card_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(42)

func _continue_after_reward(next_level_number: int) -> void:
	_commit_adventure_progress(next_level_number)
	quit()
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	Global.scene_manager.change_scene_with_data(&"store", {
		"night": false,
		"return_level": &"adventure_05_02",
		"return_scene": &"start_menu",
		"return_label": "下一关",
		"intro_hatch_line": 1,
		"intro_dialogue": ["嘿，我的邻居！我有一些新东西出售啦！"],
	})

func _place_initial_pots() -> void:
	for column in 5:
		for row in board.get_grid_rows():
			planting.preset_plant(&"flower_pot", Vector2i(column, row))
