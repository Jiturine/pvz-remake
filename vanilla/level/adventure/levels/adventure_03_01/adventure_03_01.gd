class_name Adventure0301 extends AdventureLevel
## 冒险模式 3-1

const INTRO_DIALOGUE: Array[String] = [
	"看来僵尸们要放弃进攻你的前院了。",
	"现在他们想试试你的后院。",
	"但最重要的是你不能使用你的蘑菇了！",
	"因为他们白天时要睡觉！",
	"这难道不是花花公子的作风吗？",
]

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(
		&"crazy_dave" if Global.game.player_manager.current_profile.is_first_adventure() else &"choose_your_seeds"
	)
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is BackyardDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	if Global.game.player_manager.current_profile.is_first_adventure():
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
		await show_reward_and_continue(22)


func _validate_pool_seed_selection(selected_ids: Array[StringName]) -> Dictionary:
	for plant_id in [&"lilypad", &"sea_shroom", &"tangle_kelp"]:
		if plant_id in selected_ids:
			return {}
	return {
		"title": "警告",
		"content": "你确定这关不使用睡莲吗？",
		"accept_text": "是",
		"cancel_text": "重选"
	}
