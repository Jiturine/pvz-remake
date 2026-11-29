class_name Adventure0410 extends AdventureLevel
## 冒险模式 4-10

const DAVE_INTRO_LAYER := preload("res://vanilla/level/adventure/levels/adventure_04_10/dave_intro_layer.tscn")

const INTRO_DIALOGUE: Array[String] = [
	"怎么突然间变得这么暗了？",
	"噢，这可不是什么好预兆啊。",
	"嗯，好吧，希望你能活过今晚！",
]

const CONVEYOR_WEIGHTS: Dictionary[StringName, int] = {
	&"lilypad": 25,
	&"sea_shroom": 10,
	&"magnet_shroom": 5,
	&"blover": 5,
	&"cactus": 15,
	&"starfruit": 25,
	&"split_pea": 5,
	&"pumpkin": 10,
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
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is BackyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	var weather := get_rule(&"vanilla:storm_weather") as StormWeatherRule
	weather.show_intro()
	var dave_layer := DAVE_INTRO_LAYER.instantiate() as CanvasLayer
	dave_layer.transform = board.global_transform
	board.add_child(dave_layer)
	await show_crazy_dave_dialogue(INTRO_DIALOGUE, Callable(), dave_layer)
	if is_instance_valid(dave_layer):
		dave_layer.queue_free()
	if _is_exiting(): return
	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
	weather.flash_intro()
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	_create_conveyor()
	_set_phase(Phase.Playing)
	var waves := get_rule(&"vanilla:waves") as WaveRule
	waves.first_wave_countdown_begin()
	_activate_runtime()
	add_process_handler(_update_conveyor)
	start_standard_reward_monitor(_spawn_level_reward)

func _create_conveyor() -> void:
	Global.game.main_music_playback.stop_bgm()
	_conveyor = Global.ui_manager.open_panel(&"conveyor_belt") as ConveyorBelt
	ui.enter_conveyor_game(_conveyor)
	_bind_conveyor_controller()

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
	_conveyor_controller = null
	_conveyor = null
	ui.stop()
	var dropped := drop_card_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(41)

func _bind_conveyor_controller() -> void:
	_conveyor_controller = PoolConveyorBeltController.new(_conveyor, CONVEYOR_WEIGHTS)
	_conveyor.card_pressed.connect(_on_conveyor_card_requested)
