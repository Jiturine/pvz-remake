class_name Adventure0404 extends AdventureLevel
## 冒险模式 4-4

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is BackyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	await begin_zombie_preview()
	if _is_exiting(): return
	await choose_seed_cards(_validate_pool_seed_selection)
	if _is_exiting(): return
	_set_phase(Phase.Preparing)
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	begin_sun_bank_battle()
	start_standard_reward_monitor(_spawn_level_reward)

func _spawn_level_reward() -> void:
	var reward := adventure_definition.reward
	var taco := Global.entity_registry.create(reward.drop_entity_id, &"classic") as Taco
	if taco == null:
		push_error("Adventure0404: 无法创建玉米卷奖励。")
		return
	board.add_entity(taco)
	(Component.require_comp(taco, DroppedAwardMovementComponent) as DroppedAwardMovementComponent) \
		.create_from_drop(_last_zombie_position)
	taco.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(35, 4.0)

func _continue_after_reward(next_level_number: int) -> void:
	_commit_adventure_progress(next_level_number)
	quit()
	Global.scene_manager.change_scene_with_data(&"store", {
		"night": true,
		"return_level": &"adventure_04_05",
		"return_scene": &"start_menu",
		"return_label": "下一关",
		"intro_hatch_line": 5,
		"intro_reward": 1000,
		"intro_dialogue": [
			{"text": "你找到了我的魔法零件！！", "style": CrazyDave.TalkStyle.Medium, "voice": &"dave_scream2"},
			"我必须拥有它！我给你$1000！",
			{"text": "很好！零件现在是我的啦！", "style": CrazyDave.TalkStyle.Small, "voice": &"dave_scream"},
			"为什么我要花这么多钱买你那个零件？",
			{"text": "因为我很疯—狂！", "style": CrazyDave.TalkStyle.Crazy, "voice": &"dave_crazy"},
			"看看我的小店！你会注意到我进了些新货！",
		],
	})

func _validate_pool_seed_selection(selected_ids: Array[StringName]) -> Dictionary:
	for plant_id in [&"lilypad", &"sea_shroom", &"tangle_kelp"]:
		if plant_id in selected_ids:
			return {}
	return {
		"title": "警告",
		"content": "你确定这关不使用任何水生植物吗？",
		"accept_text": "是",
		"cancel_text": "重选"
	}
