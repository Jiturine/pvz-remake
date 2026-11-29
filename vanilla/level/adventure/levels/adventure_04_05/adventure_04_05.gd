class_name Adventure0405 extends AdventureLevel
## 冒险模式 4-5

const INTRO_DIALOGUE: Array[String] = [
	"我和我的哥们，弗莱科斯卡斯特?哈维，以前在无聊的时候就打花瓶。",
	"那么哈维不在镇上，正好你来和我一起吧，哈维二号！",
	"就按照你的意愿去打破它吧，哈维！",
]

const FIRST_TRANSITION_DIALOGUE: Array[String] = [
	"哥们，你把这些花瓶都打破了，干得漂亮！",
	"用那些垃圾罐，像我砸我后面的铲子时，砸他们吧！",
	"来，我会给你更多花瓶的。",
	"小心点，别砸的太快了。",
	"僵尸的数量太多了，你处理不了这么多的，哈哈。",
]

const SECOND_TRANSITION_DIALOGUE: Array[String] = [
	"不错！",
	"这应该他们最后一波了。",
	"把他们砸掉，然后你的工作就完成了！",
]

var _scary_potter: ScaryPotterGame
var _transition_running := false
var _first_pot_opened := false

func save() -> Dictionary:
	if ui:
		ui.cancel_active_placement()
	var data := super.save()
	if data.is_empty():
		return data
	if _scary_potter:
		data["scary_potter"] = _scary_potter.save()
	data["first_pot_opened"] = _first_pot_opened
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_scary_potter = ScaryPotterGame.new(self)
	_connect_scary_potter()
	_scary_potter.restore(data.get("scary_potter", {}))
	_scary_potter.resume()
	_first_pot_opened = bool(data.get("first_pot_opened", false))
	add_process_handler(_update_scary_potter)

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	_scary_potter = ScaryPotterGame.new(self)
	_connect_scary_potter()
	_scary_potter.initialize_new_game()
	_scary_potter.update(0.0)
	await show_crazy_dave_dialogue(INTRO_DIALOGUE)
	if _is_exiting(): return
	_set_phase(Phase.Preparing)
	await _run_preparation_steps()
	if _is_exiting(): return
	ui.show_location_title(config.location_title)
	ui.show_fixed_cards([])
	ui.enter_game(true, true)
	var seed_bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if seed_bank:
		seed_bank.hide()
	economy.set_sun(0)
	Global.game.main_music_playback.ensure_bgm(config.bgm_name)
	_set_phase(Phase.Playing)
	_activate_rules()
	_show_opening_advice()
	add_process_handler(_update_scary_potter)

func _resume_battle() -> void:
	super._resume_battle()
	if not _is_exiting() and not _reward_spawned and not _first_pot_opened:
		_show_opening_advice()

func _show_opening_advice() -> void:
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "推荐在盆上使用铲子",
		"persistent": true,
	})

func _connect_scary_potter() -> void:
	_scary_potter.stage_cleared.connect(_on_stage_cleared)
	_scary_potter.seed_packet_picked.connect(_on_seed_packet_picked)
	_scary_potter.pot_opened.connect(_on_first_pot_opened)
	_scary_potter.zombie_spawned.connect(_connect_pot_zombie)
	for zombie in board.get_entities(&"zombie"):
		_connect_pot_zombie(zombie as Zombie)

func _update_scary_potter(delta: float) -> void:
	if phase == Phase.Playing:
		_scary_potter.update(delta)

func _on_first_pot_opened() -> void:
	if _first_pot_opened:
		return
	_first_pot_opened = true
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "干掉所有僵尸和花瓶来完成关卡！",
		"persistent": false,
	})


func _on_seed_packet_picked(packet: DroppedCard) -> void:
	if not is_instance_valid(packet):
		return
	var card := packet.get_card()
	if card == null:
		packet.reset_collection()
		return
	card.costs_sun = false
	card.cost = 0
	card.cost_node.hide()
	ui.begin_external_card_placement(
		card,
		func() -> void:
			if is_instance_valid(packet):
				packet.queue_free(),
		func() -> void:
			if is_instance_valid(packet):
				packet.reset_collection(),
	)

func _on_stage_cleared(stage_index: int, reward_origin: Vector2) -> void:
	if _transition_running:
		return
	ui.clear_message()
	if stage_index >= 2:
		_spawn_level_reward(reward_origin)
		return
	_transition_running = true
	_set_phase(Phase.Preparing)
	ui.cancel_active_placement()
	_scary_potter.clear_stage_entities()
	Global.audio_manager.play_sfx(&"huge_wave")
	board.camera.flash_screen(0.5, Color(1.0, 1.0, 0.8, 0.5), Color(1.0, 1.0, 0.8, 0.0))
	var lines := FIRST_TRANSITION_DIALOGUE if stage_index == 0 \
		else SECOND_TRANSITION_DIALOGUE
	await _show_stage_transition_dialogue(lines, 2 if stage_index == 0 else 1)
	if _is_exiting():
		return
	_transition_running = false
	_set_phase(Phase.Playing)

# 戴夫提到下一批花瓶时将其摆到草地上。
func _show_stage_transition_dialogue(lines: Array[String], reveal_at: int) -> void:
	_adventure_crazy_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	board.add_child(_adventure_crazy_dave)
	_adventure_crazy_dave.enter()
	await _adventure_crazy_dave.entered
	add_input_handler(_on_dave_dialogue_input)
	for index in lines.size():
		if index == reveal_at:
			_scary_potter.advance_stage()
			Global.audio_manager.play_sfx(&"plant")
		_adventure_crazy_dave.talk(lines[index])
		await _dave_dialogue_advanced
		if _is_exiting():
			break
	remove_input_handler(_on_dave_dialogue_input)
	if _is_exiting():
		return
	_adventure_crazy_dave.clear_message()
	_adventure_crazy_dave.leave()
	await _adventure_crazy_dave.left
	_adventure_crazy_dave.queue_free()
	_adventure_crazy_dave = null

func _connect_pot_zombie(zombie: Zombie) -> void:
	var jack_comp := Component.get_comp(zombie, JackInTheBoxZombieComponent) as JackInTheBoxZombieComponent
	if jack_comp and not jack_comp.exploding.is_connected(_on_jack_exploding):
		jack_comp.exploding.connect(_on_jack_exploding)

func _on_jack_exploding(explosion_origin: Vector3) -> void:
	_scary_potter.open_pots_near(explosion_origin)

func _spawn_level_reward(origin: Vector2) -> void:
	_last_zombie_position = origin
	complete(&"win")

func _begin_victory_reward() -> void:
	if _reward_spawned:
		return
	_reward_spawned = true
	_set_phase(Phase.RewardPending)
	_stop_scary_potter_runtime()
	var dropped := drop_card_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(36)


func _stop_scary_potter_runtime() -> void:
	remove_process_handler(_update_scary_potter)
	if _scary_potter == null:
		return
	if ui != null:
		ui.cancel_active_placement()
	if _scary_potter.zombie_spawned.is_connected(_connect_pot_zombie):
		_scary_potter.zombie_spawned.disconnect(_connect_pot_zombie)
	if is_instance_valid(board):
		for zombie in board.get_entities(&"zombie"):
			var jack_comp := Component.get_comp(zombie, JackInTheBoxZombieComponent) as JackInTheBoxZombieComponent
			if jack_comp and jack_comp.exploding.is_connected(_on_jack_exploding):
				jack_comp.exploding.disconnect(_on_jack_exploding)
	_scary_potter.stop()
	_scary_potter = null


func quit() -> void:
	_stop_scary_potter_runtime()
	super.quit()
