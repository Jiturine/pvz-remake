class_name Adventure0204 extends AdventureLevel
## 冒险模式 2-4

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
	await choose_seed_cards()
	if _is_exiting(): return
	await (get_rule(&"vanilla:graves") as GraveRule).reveal_initial_graves()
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
	var reward := adventure_definition.reward
	var dropped := Global.entity_registry.create(
		reward.drop_entity_id, &"classic",
	) as DroppedAlmanac
	if dropped == null:
		push_error("Adventure0204: 无法创建郊区图鉴奖励。")
		return
	board.add_entity(dropped)
	(Component.require_comp(
		dropped, DroppedItemMovementComponent,
	) as DroppedItemMovementComponent).create_from_drop(_last_zombie_position)
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(15)

func _continue_after_reward(next_level_number: int) -> void:
	var almanac := Global.ui_manager.open_panel(&"almanac", {"page": &"index"})
	if almanac != null:
		await almanac.tree_exited
	if not _is_exiting():
		super._continue_after_reward(next_level_number)
