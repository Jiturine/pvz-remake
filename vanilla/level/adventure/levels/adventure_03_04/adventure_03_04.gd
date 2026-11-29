class_name Adventure0304 extends AdventureLevel
## 冒险模式 3-4

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is BackyardDay:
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
	var keys := Global.entity_registry.create(reward.drop_entity_id, &"classic") as DroppedCarkeys
	if keys == null:
		push_error("Adventure0304: 无法创建汽车钥匙奖励。")
		return
	board.add_entity(keys)
	(Component.require_comp(keys, DroppedItemMovementComponent) as DroppedItemMovementComponent) \
		.create_from_drop(_last_zombie_position)
	keys.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(25, 4.0)

func _continue_after_reward(next_level_number: int) -> void:
	_commit_adventure_progress(next_level_number)
	quit()
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	Global.scene_manager.change_scene_with_data(&"store", {
		"night": false,
		"return_level": &"adventure_03_05",
		"return_scene": &"start_menu",
		"return_label": "下一关",
		"intro_hatch_line": 2,
		"intro_dialogue": [
			"嘿，你找到了我的车钥匙！",
			"你知道这意味着……",
			"疯狂戴夫的“花哨小玩意”正式营业了！",
			"瞧一瞧！你是否淘到了一些你中意的物品！",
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
