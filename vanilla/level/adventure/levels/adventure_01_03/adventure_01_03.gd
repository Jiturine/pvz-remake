class_name Adventure0103 extends AdventureLevel
## 冒险模式 1-3

const FIXED_CARDS: Array[StringName] = [&"peashooter", &"sunflower", &"cherry_bomb"]
const ACTIVE_ROWS: Array[int] = [1, 2, 3]

var _more_sun_tutorial_shown := false

func save() -> Dictionary:
	var data := super.save()
	if data.is_empty(): return data
	data["more_sun_tutorial_shown"] = _more_sun_tutorial_shown
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_more_sun_tutorial_shown = bool(data.get("more_sun_tutorial_shown", false))
	if board is FrontyardDay: (board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.THREE_ROWS)

func _setup(battle_board: Board, settings: LawnBattleConfig) -> void:
	super._setup(battle_board, settings)
	if _is_exiting():
		return
	planting.blockers.append(_is_cell_outside_rows.bind(ACTIVE_ROWS))
	var waves := get_rule(&"vanilla:waves") as WaveRule
	waves.row_filters.append(_filter_spawn_rows.bind(ACTIVE_ROWS))
	add_process_handler(_update_sunflower_tutorial)

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.THREE_ROWS)
	initialize_adventure_rules()

	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return

	ui.show_fixed_cards(FIXED_CARDS)
	_set_phase(Phase.Preparing)
	await ui.darken_seed_bank_cards(1.25)
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	await ui.ready_set_plant()
	if _is_exiting(): return
	_start_adventure_battle()


func _start_adventure_battle() -> void:
	begin_sun_bank_battle(false, false)
	start_standard_reward_monitor(_spawn_level_reward)

func _update_sunflower_tutorial(_delta: float) -> void:
	if not _more_sun_tutorial_shown:
		_more_sun_tutorial_shown = guide_sunflower_planting(4)

func _spawn_level_reward() -> void:
	var dropped_card := drop_card_reward()
	if dropped_card == null:
		return
	dropped_card.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if not claim_level_reward():
		return
	await show_reward_and_continue(4)
