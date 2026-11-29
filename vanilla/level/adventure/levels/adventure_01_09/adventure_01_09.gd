class_name Adventure0109 extends AdventureLevel
## 冒险模式 1-9

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	if board is FrontyardDay:
		(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.FIVE_ROWS)

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.FIVE_ROWS)
	initialize_adventure_rules()

	await begin_zombie_preview()
	if _is_exiting(): return
	await choose_seed_cards()
	if _is_exiting(): return

	_set_phase(Phase.Preparing)
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	_start_adventure_battle()

func _start_adventure_battle() -> void:
	begin_sun_bank_battle()
	start_standard_reward_monitor(_spawn_level_reward)

func _spawn_level_reward() -> void:
	var dropped := drop_note_reward()
	if dropped == null:
		return
	dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if not claim_level_reward():
		return
	await show_reward_and_continue(10, 3.0, false)
