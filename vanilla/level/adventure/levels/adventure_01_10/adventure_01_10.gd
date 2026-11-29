class_name Adventure0110 extends AdventureLevel
## 冒险模式 1-10

const CONVEYOR_WEIGHTS: Dictionary[StringName, int] = {
	&"peashooter": 20,
	&"cherry_bomb": 20,
	&"wallnut": 15,
	&"repeater": 20,
	&"snow_pea": 10,
	&"chomper": 5,
	&"potato_mine": 10,
}

var _conveyor: ConveyorBelt
var _conveyor_controller: ConveyorBeltController

func save() -> Dictionary:
	var data := super.save()
	if not data.is_empty() and is_instance_valid(_conveyor) and not _conveyor.is_queued_for_deletion():
		data["conveyor_controller"] = _conveyor_controller.save()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	if not _reward_spawned:
		_conveyor = Global.ui_manager.get_panel(&"conveyor_belt") as ConveyorBelt
		_bind_conveyor_controller()
		_conveyor_controller.restore(data.get("conveyor_controller", {}))
		add_process_handler(_update_conveyor)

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
	await finish_zombie_preview()
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	_start_conveyor_battle()

func _start_conveyor_battle() -> void:
	Global.game.main_music_playback.select_bgm(config.bgm_name)
	var waves := get_rule(&"vanilla:waves") as WaveRule
	_conveyor = Global.ui_manager.open_panel(&"conveyor_belt") as ConveyorBelt
	ui.enter_conveyor_game(_conveyor)
	_bind_conveyor_controller()
	_set_phase(Phase.Playing)
	waves.first_wave_countdown_begin()
	_activate_runtime()
	add_process_handler(_update_conveyor)
	start_standard_reward_monitor(_spawn_level_reward)

func _on_conveyor_card_requested(card: Card, index: int) -> void:
	ui.begin_external_card_placement(card, func() -> void:
		var consumed := _conveyor.remove_card(index)
		if consumed:
			consumed.queue_free()
	)

func _update_conveyor(delta: float) -> void:
	if _conveyor_controller:
		_conveyor_controller.update(delta)

func _spawn_level_reward() -> void:
	remove_process_handler(_update_conveyor)
	ui.stop()
	var dropped := drop_card_reward()
	if dropped == null:
		return
	dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if not claim_level_reward():
		return
	await show_reward_and_continue(11)

func _bind_conveyor_controller() -> void:
	_conveyor_controller = WeightedConveyorBeltController.new(_conveyor, CONVEYOR_WEIGHTS)
	_conveyor.card_pressed.connect(_on_conveyor_card_requested)
