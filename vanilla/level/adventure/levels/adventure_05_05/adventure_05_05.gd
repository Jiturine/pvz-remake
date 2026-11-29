class_name Adventure0505 extends AdventureLevel
## 冒险模式 5-5

const CONVEYOR_WEIGHTS: Dictionary[StringName, int] = {
	&"flower_pot": 50,
	&"chomper": 25,
	&"pumpkin": 15,
	&"cherry_bomb": 10,
}

const INTRO_DIALOGUE: Array[String] = [
	"我不得不警告你……",
	"你会讨厌下一关的。",
	"为什么？因为接下来是一个接一个的蹦极僵尸。",
	"我讨厌这些困惑的蹦极僵尸!!!",
	"我讨厌他们！",
	"讨厌他们有着那种激情！",
	"还有复仇的野心！",
	"哇—靠——！他们中的精英来了！",
]

var _conveyor: ConveyorBelt
var _conveyor_controller: ConveyorBeltController

func save() -> Dictionary:
	var data := super.save()
	if not data.is_empty() and is_instance_valid(_conveyor) and not _conveyor.is_queued_for_deletion():
		data["conveyor_controller"] = _conveyor_controller.save()
	return data

func restore(data: Dictionary) -> void:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	super.restore(data)
	if _is_exiting():
		return
	waves.wave_spawn_handler = _spawn_bungee_wave
	if not _reward_spawned:
		_conveyor = Global.ui_manager.get_panel(&"conveyor_belt") as ConveyorBelt
		_bind_conveyor_controller()
		_conveyor_controller.restore(data.get("conveyor_controller", {}))
		add_process_handler(_update_conveyor)


func run() -> void:
	var profile := Global.game.player_manager.current_profile
	if profile.adventure_level == 45 and not profile.completed_tutorials.get(&"zen_garden", false):
		quit()
		Global.scene_manager.change_scene_with_data(&"vanilla:greenhouse", {"adventure_tutorial": true})
		return

	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is RoofDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()
	_configure_bungee_waves()
	_place_initial_pots()
	var dialogue: Array[String] = []
	if Global.game.player_manager.current_profile.completed_tutorials.get(&"zen_garden", false):
		dialogue.assign([
			"禅境花园，很漂亮，对吧？",
			"你随时都可以从主菜单那里来到这个花园。",
			"但是够了！是时间保卫你的房子了！"
		])
	dialogue.append_array(INTRO_DIALOGUE)
	await show_crazy_dave_dialogue(dialogue)
	if _is_exiting(): return
	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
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
	Global.game.main_music_playback.ensure_bgm(config.bgm_name)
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
		await show_reward_and_continue(46)

func _configure_bungee_waves() -> void:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	for wave in waves.config.wave_num:
		if not waves.is_big_wave(wave):
			continue
		if wave != waves.config.wave_num - 1:
			waves.waves_data[wave].clear()
		for index in 5:
			waves.waves_data[wave].push_front(&"bungee_zombie")
	waves.wave_spawn_handler = _spawn_bungee_wave

func _place_initial_pots() -> void:
	for column in 3:
		for row in board.get_grid_rows():
			planting.preset_plant(&"flower_pot", Vector2i(column, row))

func _spawn_bungee_wave(wave: int) -> int:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	var cells: Array[Vector2i] = []
	var weights: Array[int] = []
	for column in range(4, board.get_grid_columns()):
		for row in board.get_grid_rows():
			cells.append(Vector2i(column, row))
			weights.append(10000)
	var total_health := 0
	if waves.is_big_wave(wave):
		ui.clear_message()
		Global.ui_manager.open_panel(&"tutorial_message", {
			"text": "蹦极僵尸来啦！",
			"persistent": false,
		})
	for id in waves.waves_data[wave]:
		var zombie := Global.entity_registry.create(id, &"classic") as Zombie
		if id == &"bungee_zombie":
			var target := ZombieSpawner.pick_bungee_target(board)
			if target.x < 0:
				zombie.free()
				continue
			ZombieSpawner.place_created(board, zombie, board.coord_grid_to_3d(target.x, target.y))
			continue
		var total_weight := 0
		for weight in weights:
			total_weight += weight
		var roll := randi_range(0, total_weight - 1)
		var selected := 0
		for index in weights.size():
			roll -= weights[index]
			if roll < 0:
				selected = index
				break
		weights[selected] = 1
		var coord := cells[selected]
		var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		position_comp.position_3d = board.coord_grid_to_3d(coord.x, coord.y)
		position_comp.shadow_surface_z = position_comp.position_3d.z
		var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
		total_health += health_comp.get_current_total_health()
		var carrier := Global.entity_registry.create(&"bungee_zombie", &"classic") as BungeeZombie
		var delivery_comp := Component.require_comp(carrier, BungeeZombieComponent) as BungeeZombieComponent
		delivery_comp.configure_delivery(zombie, coord)
		ZombieSpawner.place_created(board, zombie, position_comp.position_3d)
		ZombieSpawner.place_created(board, carrier, position_comp.position_3d)
	return total_health


func _bind_conveyor_controller() -> void:
	_conveyor_controller = RoofConveyorBeltController.new(_conveyor, CONVEYOR_WEIGHTS)
	_conveyor.card_pressed.connect(_on_conveyor_card_requested)
