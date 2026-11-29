class_name Adventure0205 extends AdventureLevel
## 冒险模式 2-5

const FIXED_CARDS: Array[StringName] = [
	&"potato_mine", &"grave_buster", &"cherry_bomb",
]
const INTRO_DIALOGUE: Array[String] = [
	"玩过“敲击僵尸”的游戏吗？",
	"这就像是玩敲地鼠。",
	"你看，那些毛茸茸的小老鼠是在你的草坪里打洞吗？",
	"耶，就像那样，但不是鼹鼠，而是僵尸。",
	"并且不是铁锹，是短槌。",
	"当然不是我，是你！",
]
const HAMMER_SCENE := preload("res://vanilla/global/shared_content/hammer/hammer.tscn")

var _whack_game: WhackAZombieGame
var _hammer_cursor: HammerCursor

func save() -> Dictionary:
	var data := super.save()
	if _whack_game:
		data["whack_game"] = _whack_game.save()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_whack_game = WhackAZombieGame.new(self)
	_connect_whack_game()
	_whack_game.restore(data.get("whack_game", {}))
	_hammer_cursor = Global.ui_manager.open_panel(&"hammer_cursor") as HammerCursor
	add_process_handler(_update_whack_ui)
	add_input_handler(_on_whack_input)

func quit() -> void:
	_stop_whack_runtime()
	if economy and economy.sun_changed.is_connected(_on_whack_sun_changed):
		economy.sun_changed.disconnect(_on_whack_sun_changed)
	super.quit()

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	ui.configure_progress_meter({"wave_num": 8, "flag_waves": [7]})
	initialize_adventure_rules()
	_whack_game = WhackAZombieGame.new(self)
	_connect_whack_game()
	_whack_game.initialize_new_game()

	ui.show_location_title(config.location_title)
	await _show_whack_intro()
	if _is_exiting():
		return
	await _run_preparation_steps()
	if _is_exiting():
		return
	_start_whack_battle()

func _show_whack_intro() -> void:
	_adventure_crazy_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	board.add_child(_adventure_crazy_dave)
	_adventure_crazy_dave.enter()
	await _adventure_crazy_dave.entered
	add_input_handler(_on_dave_dialogue_input)
	for index in INTRO_DIALOGUE.size():
		var handing := index >= 4
		if index == 4:
			var hammer := HAMMER_SCENE.instantiate() as Hammer
			hammer.show_whack_pose()
			_adventure_crazy_dave.set_handing_visual(hammer)
		_adventure_crazy_dave.talk(INTRO_DIALOGUE[index], CrazyDave.TalkStyle.Medium, handing)
		if index == 5:
			_whack_game.reveal_initial_graves()
		await _dave_dialogue_advanced
		if _is_exiting():
			break
	remove_input_handler(_on_dave_dialogue_input)
	if _is_exiting():
		return
	_adventure_crazy_dave.clear_message()
	_adventure_crazy_dave.set_handing_visual(null)
	_adventure_crazy_dave.leave()
	await _adventure_crazy_dave.left
	_adventure_crazy_dave.queue_free()
	_adventure_crazy_dave = null

func _start_whack_battle() -> void:
	Global.game.main_music_playback.ensure_bgm(config.bgm_name)
	ui.show_fixed_cards(FIXED_CARDS)
	ui.enter_game(false, false)
	var seed_bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if seed_bank:
		seed_bank.hide()
	economy.set_sun(0)
	economy.sun_changed.connect(_on_whack_sun_changed)
	_hammer_cursor = Global.ui_manager.open_panel(&"hammer_cursor") as HammerCursor
	_set_phase(Phase.Playing)
	_activate_rules()
	add_process_handler(_update_whack_ui)
	add_input_handler(_on_whack_input)
	_whack_game.start()

func _connect_whack_game() -> void:
	_whack_game.wave_started.connect(_on_whack_wave_started)
	_whack_game.final_wave_started.connect(_on_whack_final_wave_started)
	_whack_game.normal_zombie_whacked.connect(_on_normal_zombie_whacked)
	_whack_game.completed.connect(_spawn_level_reward)
	_whack_game.failed.connect(_on_whack_failed)

func _on_whack_input(event: InputEvent) -> void:
	if phase != Phase.Playing or ui.is_plant_placement_active():
		return
	if not event is InputEventMouseButton or not event.pressed \
			or event.button_index != MOUSE_BUTTON_LEFT:
		return
	_hammer_cursor.strike()
	Global.audio_manager.play_sfx(&"hammer_swing")
	var world_position: Vector2 = board.get_viewport().get_canvas_transform().affine_inverse() * event.position
	_whack_game.whack(world_position, event.position)
	board.get_viewport().set_input_as_handled()

func _update_whack_ui(_delta: float) -> void:
	if _hammer_cursor:
		_hammer_cursor.visible = not ui.is_plant_placement_active()

func _on_whack_sun_changed(value: int) -> void:
	if value <= 0:
		return
	var seed_bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if seed_bank and not seed_bank.visible:
		seed_bank.show()
		seed_bank.enter()

func _on_whack_wave_started(wave_index: int) -> void:
	ui.on_wave_started(wave_index)

func _on_whack_final_wave_started() -> void:
	var rewind := Global.ui_manager.open_panel(&"game_rewind") as GameRewind
	if rewind:
		await rewind.final_wave()
		if Global.ui_manager.get_panel(&"game_rewind") == rewind:
			Global.ui_manager.close_panel_instance(rewind)

func _on_normal_zombie_whacked(world_position: Vector2, viewport_position: Vector2) -> void:
	_last_zombie_position = world_position
	if _hammer_cursor:
		_hammer_cursor.show_pow(viewport_position)

func _spawn_level_reward() -> void:
	complete(&"win")

func _begin_victory_reward() -> void:
	if _reward_spawned:
		return
	_reward_spawned = true
	_set_phase(Phase.RewardPending)
	_stop_whack_runtime()
	var dropped := drop_card_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(16)

func _on_whack_failed() -> void:
	_stop_whack_runtime()
	complete(&"lose")
	quit()

func _stop_whack_runtime() -> void:
	for rule in rules:
		rule.stop()
	remove_process_handler(_update_whack_ui)
	remove_input_handler(_on_whack_input)
	if _whack_game:
		_whack_game.stop()
	Global.ui_manager.close_panel(&"hammer_cursor")
	_hammer_cursor = null

func _resume_battle() -> void:
	_whack_game.start()
	if not economy.sun_changed.is_connected(_on_whack_sun_changed):
		economy.sun_changed.connect(_on_whack_sun_changed)
