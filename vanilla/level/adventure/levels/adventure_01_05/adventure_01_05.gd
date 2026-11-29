class_name Adventure0105 extends AdventureLevel
## 冒险模式 1-5：铲子教学与坚果保龄球

signal dialogue_advanced

const TUTORIAL_PLANTS: Array[Vector2i] = [Vector2i(5, 1), Vector2i(7, 2), Vector2i(6, 3)]
const NO_CARDS: Array[StringName] = []

const BOWLING_WEIGHTS: Dictionary[StringName, int] = {&"wallnut": 85, &"explode_o_nut": 15}

const INTRO_DIALOGUE: Array[String] = [
	"你好，我的邻居！",
	"我的名字叫疯狂的戴夫。",
	"但你叫我疯狂的戴夫就行了。",
	"听好，我有个惊喜要给你。",
	"但是首先，你必须清理下你的草坪。",
	"用你的铲子挖出那些植物！",
	"开始挖吧！",
]

const BOWLING_DIALOGUE: Array[String] = [
	"好的，干得不错，现在给你个惊喜……",
	"我们去玩保龄球！",
	"嘿，拿好这个坚果墙！",
	"为什么我要给你坚果墙？",
	"因为我发~~~疯了！！！！！",
	"现在出发！给我赢个冠军回来！",
]

var _conveyor: ConveyorBelt
var _conveyor_controller: ConveyorBeltController
var _crazy_dave: CrazyDave

func save() -> Dictionary:
	var data := super.save()
	if not data.is_empty() and is_instance_valid(_conveyor) and not _conveyor.is_queued_for_deletion():
		data["conveyor_controller"] = _conveyor_controller.save()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	planting.blockers.append(_outside_bowling_columns)
	_show_bowling_stripe()
	if not _reward_spawned:
		_conveyor = Global.ui_manager.get_panel(&"conveyor_belt") as ConveyorBelt
		_bind_conveyor_controller()
		_conveyor_controller.restore(data.get("conveyor_controller", {}))
		add_process_handler(_update_bowling)

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.FIVE_ROWS)
	planting.blockers.append(_outside_bowling_columns)
	initialize_adventure_rules()
	_spawn_tutorial_plants()
	await _run_dave_dialogue(INTRO_DIALOGUE, false)
	if _is_exiting():
		return
	await _run_shovel_tutorial()
	if _is_exiting():
		return
	await _run_dave_dialogue(BOWLING_DIALOGUE, true)
	if _is_exiting():
		return
	await _run_preparation_steps()
	if _is_exiting():
		return
	_start_bowling_battle()

func _spawn_tutorial_plants() -> void:
	for coord in TUTORIAL_PLANTS:
		var plant := planting.preset_plant(&"peashooter", coord)
		if plant != null:
			battle_achievements.planted[plant.entity_id] = null


func _run_dave_dialogue(lines: Array[String], bowling_intro: bool) -> void:
	if _crazy_dave == null:
		_crazy_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
		# 戴夫的 reanim 坐标已经与主场景一致，直接挂到场地 Others。
		board.add_child(_crazy_dave)
	_crazy_dave.enter()
	await _crazy_dave.entered
	add_input_handler(_on_dialogue_input)
	for index in lines.size():
		if bowling_intro and index == 1:
			_show_bowling_stripe()
		if bowling_intro and index == 2:
			_show_dave_wallnut()
		var style := CrazyDave.TalkStyle.Auto
		var voice: StringName = &""
		if (not bowling_intro and index == 6) or (bowling_intro and index == 5):
			style = CrazyDave.TalkStyle.Small
			voice = &"dave_scream"
		elif bowling_intro and index == 2:
			voice = &"dave_scream2"
		elif bowling_intro and index == 4:
			style = CrazyDave.TalkStyle.Crazy
		_crazy_dave.talk(lines[index], style, bowling_intro and index == 2, voice)
		await dialogue_advanced
	remove_input_handler(_on_dialogue_input)
	_crazy_dave.clear_message()
	_crazy_dave.set_handing_visual(null)
	_crazy_dave.leave()
	await _crazy_dave.left


func _on_dialogue_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		dialogue_advanced.emit()
		board.get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_SPACE, KEY_ENTER]:
		dialogue_advanced.emit()
		board.get_viewport().set_input_as_handled()


func _show_dave_wallnut() -> void:
	var wallnut := Global.entity_registry.create_without_components(
		&"wallnut",
	) as Wallnut
	if wallnut:
		_crazy_dave.set_handing_visual(wallnut)
		wallnut.setup_preview()

func _run_shovel_tutorial() -> void:
	_set_phase(Phase.Preparing)
	ui.show_fixed_cards(NO_CARDS)
	ui.enter_game(false, false)
	ui.show_shovel_bank()
	var shovel_bank := Global.ui_manager.get_panel(&"shovel_bank") as ShovelBank
	var initial_count := _count_tutorial_plants()
	var show_pickup := func() -> void:
		if _count_tutorial_plants() == initial_count:
			shovel_bank.show_tutorial_arrow()
			_show_shovel_advice("点击拾取铲子！")
	var show_dig := func() -> void:
		shovel_bank.hide_tutorial_arrow()
		if _count_tutorial_plants() == initial_count:
			_show_shovel_advice("点击移除一颗植物！")
	ui.shovel_picked_up.connect(show_dig)
	ui.shovel_put_away.connect(show_pickup)
	show_pickup.call()
	while _count_tutorial_plants() > 0:
		await plant_shoveled
		if _count_tutorial_plants() > 0:
			_show_shovel_advice("一直挖吧，直到你的草坪上没有植物！")
	ui.shovel_picked_up.disconnect(show_dig)
	ui.shovel_put_away.disconnect(show_pickup)
	shovel_bank.hide_tutorial_arrow()
	ui.clear_message()
	ui.stop()

func _show_shovel_advice(text: String) -> void:
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {"text": text, "persistent": true})

func _count_tutorial_plants() -> int:
	var count := 0
	for coord in TUTORIAL_PLANTS:
		var plant := board.get_plant(coord, &"main")
		if plant != null and plant.entity_id == &"peashooter":
			count += 1
	return count


func _start_bowling_battle() -> void:
	Global.game.main_music_playback.select_bgm(config.bgm_name)
	var waves := get_rule(&"vanilla:waves") as WaveRule
	_show_bowling_stripe()
	_conveyor = Global.ui_manager.open_panel(&"conveyor_belt", {"scenario": &"wallnut_bowling"}) as ConveyorBelt
	ui.enter_conveyor_game(_conveyor, false)
	_bind_conveyor_controller()
	# 开场预先加入一张坚果，但应从右侧随传送带进入
	var first_card := Global.game.card_manager.create_plant_card(&"wallnut", &"wallnut_bowling")
	if first_card:
		_conveyor.add_card(first_card)
	_set_phase(Phase.Playing)
	waves.first_wave_countdown_begin()
	_activate_runtime()
	add_process_handler(_update_bowling)
	start_standard_reward_monitor(_spawn_level_reward)


func _show_bowling_stripe() -> void:
	for entity in board.get_entities(&"board_object"):
		if entity.entity_id == &"stripe" and not entity.is_queued_for_deletion():
			return
	var stripe := Global.entity_registry.create(&"stripe", &"classic")
	board.add_entity(stripe)
	stripe.global_position = board.to_global(board.coord_3d_to_2d(Vector3(3.0, 0.0, 0.0)) + Vector2(0.0, -3.0))

func _on_conveyor_card_requested(card: Card, index: int) -> void:
	ui.begin_external_card_placement(card, func() -> void:
		var consumed := _conveyor.remove_card(index)
		if consumed:
			consumed.queue_free()
	)

func _update_bowling(delta: float) -> void:
	if _conveyor_controller:
		_conveyor_controller.update(delta)

func _outside_bowling_columns(_plant_id: StringName, grid_coord: Vector2i) -> bool:
	return grid_coord.x > 2

func _spawn_level_reward() -> void:
	remove_process_handler(_update_bowling)
	ui.stop()
	var dropped := drop_card_reward()
	if dropped == null:
		return
	dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if not claim_level_reward():
		return
	await show_reward_and_continue(6, 3.0, false)

func _bind_conveyor_controller() -> void:
	_conveyor_controller = BowlingConveyorBeltController.new(_conveyor, BOWLING_WEIGHTS)
	_conveyor_controller.time_left = 4.0
	_conveyor.card_pressed.connect(_on_conveyor_card_requested)

class BowlingConveyorBeltController extends WeightedConveyorBeltController:
	func add_card(card_id: StringName, _scenario: StringName = &"classic") -> Card:
		return super.add_card(card_id, &"wallnut_bowling")
