class_name Adventure0102 extends AdventureLevel
## 冒险模式 1-2

const FIXED_CARDS: Array[StringName] = [&"peashooter", &"sunflower"]
const ACTIVE_ROWS: Array[int] = [1, 2, 3]
const SUNFLOWER_SLOT := 1
const SUNFLOWER_INTRO_ADVICE := "向日葵是极其重要的植物！"

var _sunflower_tutorial_complete := false
var _sunflower_intro_remaining := 5.0
var _first_wave_warning_shown := false

func save() -> Dictionary:
	var data := super.save()
	if data.is_empty(): return data
	data["sunflower_tutorial_complete"] = _sunflower_tutorial_complete
	data["sunflower_intro_remaining"] = _sunflower_intro_remaining
	data["first_wave_warning_shown"] = _first_wave_warning_shown
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_sunflower_tutorial_complete = bool(data.get("sunflower_tutorial_complete", false))
	_sunflower_intro_remaining = float(data.get("sunflower_intro_remaining", 0.0))
	_first_wave_warning_shown = bool(data.get("first_wave_warning_shown", false))
	if board is FrontyardDay: (board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.THREE_ROWS)

func _setup(battle_board: Board, settings: LawnBattleConfig) -> void:
	super._setup(battle_board, settings)
	if _is_exiting():
		return
	planting.blockers.append(_is_cell_outside_rows.bind(ACTIVE_ROWS))
	var waves := get_rule(&"vanilla:waves") as WaveRule
	waves.row_filters.append(_filter_spawn_rows.bind(ACTIVE_ROWS))
	if Global.game.player_manager.current_profile.is_first_adventure():
		plant_placed.connect(_on_tutorial_plant_placed)
		add_battle_process_handler(_update_sunflower_tutorial)
	else:
		waves.config.first_wave_countdown = 18.0

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardDay:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.ONE_ROW)
	initialize_adventure_rules()

	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
	await (board as FrontyardDay).roll_out_three_rows()
	if _is_exiting(): return

	ui.show_fixed_cards(FIXED_CARDS)
	_set_phase(Phase.Preparing)
	await ui.darken_seed_bank_cards(1.25)
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	_start_adventure_battle()
	if Global.game.player_manager.current_profile.is_first_adventure():
		_show_sunflower_advice(SUNFLOWER_INTRO_ADVICE)


func _resume_battle() -> void:
	super._resume_battle()
	if not _sunflower_tutorial_complete and _sunflower_intro_remaining > 0.0 \
			and Global.game.player_manager.current_profile.is_first_adventure():
		_show_sunflower_advice(SUNFLOWER_INTRO_ADVICE, _sunflower_intro_remaining)

func _start_adventure_battle() -> void:
	begin_sun_bank_battle(false, false)
	start_standard_reward_monitor(_spawn_level_reward)

func _update_sunflower_tutorial(delta: float) -> void:
	if _sunflower_tutorial_complete:
		return
	var bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if bank != null and bank.cards.size() > SUNFLOWER_SLOT:
		var card := bank.cards[SUNFLOWER_SLOT]
		if card != null and card.enabled:
			ui.show_card_tutorial_arrow(SUNFLOWER_SLOT)
		else:
			ui.hide_card_tutorial_arrow(SUNFLOWER_SLOT)

	if _sunflower_intro_remaining > 0.0:
		_sunflower_intro_remaining -= delta
		if _sunflower_intro_remaining <= 0.0:
			_show_sunflower_advice("请至少种下三棵向日葵！")
		return

	var waves := get_rule(&"vanilla:waves") as WaveRule
	if not _first_wave_warning_shown and waves.current_wave == -1 and waves.current_countdown <= 7.5:
		_first_wave_warning_shown = true
		_show_sunflower_advice("至少种下三棵向日葵，来提高你在僵尸进攻下的生存率！")


func _on_tutorial_plant_placed(plant_id: StringName, _coord: Vector2i) -> void:
	if _sunflower_tutorial_complete or plant_id != &"sunflower":
		return
	var count := count_plants(&"sunflower")
	if count == 2:
		_show_sunflower_advice("向日葵越多，你种植物的速度越快！")
	elif count >= 3:
		_sunflower_tutorial_complete = true
		ui.hide_card_tutorial_arrow(SUNFLOWER_SLOT)
		var waves := get_rule(&"vanilla:waves") as WaveRule
		if waves.current_wave == -1:
			waves.current_countdown = 9.99
			waves.current_countdown_start = 9.99


func _show_sunflower_advice(text: String, duration := 5.0) -> void:
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": text,
		"duration": duration,
	})

func _spawn_level_reward() -> void:
	var dropped_card := drop_card_reward()
	if dropped_card == null:
		return
	dropped_card.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if not claim_level_reward():
		return
	await show_reward_and_continue(3)
