class_name Adventure0305 extends AdventureLevel
## 冒险模式 3-5：

const CONVEYOR_WEIGHTS: Dictionary[StringName, int] = {
	&"lilypad": 25,
	&"wallnut": 15,
	&"peashooter": 25,
	&"cherry_bomb": 35,
}

const INTRO_DIALOGUE: Array[String] = [
	"僵尸的进攻计划其实是件有趣的事情。有时他们会来的很少。",
	"很少但很划算！",
	"防守好你的小腿吧！",
]

const LITTLE_SCALE := 0.5
const LITTLE_HEALTH_DIVISOR := 4

var _conveyor: ConveyorBelt
var _conveyor_controller: ConveyorBeltController
var _configured_zombies: Dictionary[int, bool] = {}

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

func _setup(board: Board, config: LawnBattleConfig) -> void:
	super._setup(board, config)
	if _is_exiting():
		return
	board.zombies_node.child_entered_tree.connect(_on_zombie_entered)

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is BackyardDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	zombie_preview.preview_capacity = 15
	zombie_preview.position_jitter_px = 25
	# Challenge::InitLevel 将首波倒计时设为 200cs；后续普通波固定为 750cs。
	initialize_adventure_rules()
	await show_crazy_dave_dialogue(INTRO_DIALOGUE)
	if _is_exiting(): return
	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	_start_conveyor_battle()

func _on_zombie_entered(node: Node) -> void:
	var zombie := node as Zombie
	if zombie == null or zombie.is_queued_for_deletion():
		return
	if _configured_zombies.has(zombie.get_instance_id()):
		return
	_configured_zombies[zombie.get_instance_id()] = true
	zombie.visual_scale = LITTLE_SCALE
	if zombie.body:
		zombie.body.scale *= LITTLE_SCALE
	if zombie.shadow:
		zombie.shadow.scale *= LITTLE_SCALE
	var movement := Component.get_comp(zombie, ZombieGroundMovementComponent) \
		as ZombieGroundMovementComponent
	if movement:
		movement.root_motion_animation_scale = LITTLE_SCALE
	if zombie.is_restoring:
		return
	var health_comp := Component.get_comp(zombie, HealthComponent) as HealthComponent
	if health_comp:
		health_comp.max_health = maxi(floori(
			float(health_comp.max_health) / LITTLE_HEALTH_DIVISOR), 1)
		health_comp.current_health = maxi(
			floori(float(health_comp.current_health) / LITTLE_HEALTH_DIVISOR), 1,
		)
	for child in zombie.get_children():
		var armor_comp := child as ZombieArmorComponent
		if armor_comp == null:
			continue
		armor_comp.max_armor_health = maxi(
			floori(float(armor_comp.max_armor_health) / LITTLE_HEALTH_DIVISOR), 1,
		)
		armor_comp.current_armor_health = maxi(
			floori(float(armor_comp.current_armor_health) / LITTLE_HEALTH_DIVISOR), 1,
		)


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
		await show_reward_and_continue(26)

func quit() -> void:
	if is_instance_valid(board) and board.zombies_node.child_entered_tree.is_connected(_on_zombie_entered):
		board.zombies_node.child_entered_tree.disconnect(_on_zombie_entered)
	_configured_zombies.clear()
	super.quit()

func _bind_conveyor_controller() -> void:
	_conveyor_controller = WeightedConveyorBeltController.new(_conveyor, CONVEYOR_WEIGHTS)
	_conveyor.card_pressed.connect(_on_conveyor_card_requested)
