class_name Adventure0210 extends AdventureLevel
## 冒险模式 2-10

const CONVEYOR_WEIGHTS: Dictionary[StringName, int] = {
	&"grave_buster": 20,
	&"ice_shroom": 15,
	&"doom_shroom": 15,
	&"hypno_shroom": 10,
	&"scaredy_shroom": 15,
	&"fume_shroom": 15,
	&"puff_shroom": 10,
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
	if not battle_board is FrontyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
	await (get_rule(&"vanilla:graves") as GraveRule).reveal_initial_graves()
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	_start_conveyor_battle()


func _start_conveyor_battle() -> void:
	Global.game.main_music_playback.ensure_bgm(config.bgm_name)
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
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)


func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(21)

class NightConveyorBeltController extends WeightedConveyorBeltController:
	func get_card_weight(card_id: StringName, current_cards: Array[StringName]) -> int:
		if card_id == &"grave_buster":
			var board := Global.get_scene_root() as Board
			var total_count := current_cards.count(card_id)
			for plant in board.get_entities(&"plant"):
				if plant.entity_id == card_id:
					total_count += 1
			if board.get_tombstones().size() <= total_count:
				return 0
		return super.get_card_weight(card_id, current_cards)

func _bind_conveyor_controller() -> void:
	_conveyor_controller = NightConveyorBeltController.new(_conveyor, CONVEYOR_WEIGHTS)
	_conveyor.card_pressed.connect(_on_conveyor_card_requested)
