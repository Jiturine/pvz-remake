class_name Adventure0401 extends AdventureLevel
## 冒险模式 4-1

const INTRO_DIALOGUE: Array[String] = [
	"你知道，他们曾叫我“迷雾男”。",
	"因为我曾停留在雾中并突然从人群中跳出！",
	"噢，那都是过去的事了。",
]

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is BackyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	await show_crazy_dave_dialogue(INTRO_DIALOGUE)
	if _is_exiting(): return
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
	var dropped := drop_card_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(32)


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
