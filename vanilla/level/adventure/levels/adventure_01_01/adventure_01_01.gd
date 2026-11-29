class_name Adventure0101 extends AdventureLevel
## 冒险模式 1-1

## 草皮展开完成时发出
signal sod_intro_finished

## 玩家完成两次种植、首波倒计时开始时发出
signal planting_tutorial_finished

const SODDED_ROW := 2
const ACTIVE_ROWS: Array[int] = [SODDED_ROW]
const REQUIRED_PLANT_COUNT := 2
const FIXED_CARDS: Array[StringName] = [&"peashooter"]

var _planted_count: int = 0
var _waves_started: bool = false
var _second_card_hint_generation := 0
var _sun_hint_visible := false
var _sun_collected_hint_visible := false
var _shown_card_advice: Dictionary[StringName, bool] = {}
var _shown_sun_pickup_hint := false

func save() -> Dictionary:
	var data := super.save()
	if data.is_empty():
		return data
	data["planted_count"] = _planted_count
	data["waves_started"] = _waves_started
	data["sun_collected_hint_visible"] = _sun_collected_hint_visible
	data["shown_card_advice"] = _shown_card_advice.duplicate()
	data["shown_sun_pickup_hint"] = _shown_sun_pickup_hint
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_planted_count = int(data.get("planted_count", 0))
	_waves_started = bool(data.get("waves_started", false))
	_sun_collected_hint_visible = bool(data.get("sun_collected_hint_visible", false))
	_shown_sun_pickup_hint = bool(data.get("shown_sun_pickup_hint", _sun_collected_hint_visible))
	_shown_card_advice.assign(data.get("shown_card_advice", {}))
	if board is FrontyardDay:
		(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.ONE_ROW)

func _setup(battle_board: Board, settings: LawnBattleConfig) -> void:
	super._setup(battle_board, settings)
	if _is_exiting():
		return
	planting.blockers.append(_is_cell_outside_rows.bind(ACTIVE_ROWS))
	var waves := get_rule(&"vanilla:waves") as WaveRule
	waves.row_filters.append(_filter_spawn_rows.bind(ACTIVE_ROWS))
	var sky_sun := get_rule(&"vanilla:sky_sun") as SkySunRule
	sky_sun.sun_spawned.connect(_on_sky_sun_spawned)
	sun_collected.connect(_on_sun_collected)
	plant_placed.connect(_on_plant_placed)
	ui.card_became_ready.connect(_on_card_became_ready)
	ui.card_picked_up.connect(_on_card_picked_up)
	ui.seed_bank_card_rejected.connect(_show_seed_bank_card_advice)

## 进入 1-1，依次执行场地预览、铺草皮、首次种植和四波战斗。
func run() -> void:
	var profile := Global.game.player_manager.current_profile
	if profile.is_first_adventure() and profile.adventure_level == 1:
		var intro := Global.scene_manager.change_scene_with_data(&"adventure_intro", {}) as AdventureIntroScene
		if intro == null:
			return
		var completed: bool = await intro.finished
		if not completed or _is_exiting() or Global.get_scene_root() != intro:
			return
	Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardDay:
		return

	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	(board as FrontyardDay).set_sod_layout(FrontyardDay.SodLayout.UNSODDED)
	initialize_adventure_rules()

	await begin_zombie_preview()
	if _is_exiting(): return
	await finish_zombie_preview()
	if _is_exiting(): return
	await (board as FrontyardDay).roll_out_one_row()
	if _is_exiting(): return
	await _run_preparation_steps()
	if _is_exiting(): return
	sod_intro_finished.emit()

	Global.game.main_music_playback.select_bgm(config.bgm_name)
	ui.show_fixed_cards(FIXED_CARDS)
	_set_phase(Phase.Playing)
	ui.enter_game(false, false)
	_bind_card_advice()
	economy.set_sun(config.initial_sun)
	# 初始卡片已经可用，不会触发从禁用到可用的事件，主动进入第一步教学。
	_on_card_became_ready(0)
	_activate_rules()
	start_standard_reward_monitor(_spawn_level_reward)


## 新局和读档都按教程进度启动规则。
func _activate_rules() -> void:
	for rule in rules:
		if rule is SkySunRule and _planted_count == 0:
			continue
		if rule is WaveRule and not _waves_started:
			continue
		rule.start()


func _on_plant_placed(_plant_id: StringName, _grid_coord: Vector2i) -> void:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	if _waves_started:
		return
	_planted_count += 1
	ui.hide_card_tutorial_arrow(0)
	if _planted_count == 1:
		_show_first_plant_advice()
		# 第一株种下前暂停天降阳光，种下后把首次倒计时固定为4s
		var sky_sun := get_rule(&"vanilla:sky_sun") as SkySunRule
		if sky_sun != null:
			sky_sun.current_countdown = 4.0
			sky_sun.start()
	if _planted_count < REQUIRED_PLANT_COUNT:
		return
	_waves_started = true
	_sun_hint_visible = false
	_sun_collected_hint_visible = false
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "别让僵尸靠近你的房子！",
		"persistent": false,
	})
	waves.first_wave_countdown_begin()
	waves.start()
	planting_tutorial_finished.emit()


func _on_card_became_ready(card_index: int) -> void:
	if phase != Phase.Playing:
		return
	if card_index == 0 and _planted_count < REQUIRED_PLANT_COUNT:
		_sun_hint_visible = false
		_sun_collected_hint_visible = false
		ui.clear_message()
		if _planted_count == 1:
			# 对应 ADVICE_ENOUGH_SUN，原版等待四秒才再次显示选卡箭头。
			_second_card_hint_generation += 1
			var hint_generation := _second_card_hint_generation
			Global.ui_manager.open_panel(&"tutorial_message", {
				"text": "太棒了！你已为种一棵植物收集得够多了！",
				"persistent": true,
			})
			await wait_for(4.0)
			if _is_exiting() or _waves_started or hint_generation != _second_card_hint_generation:
				return
			ui.clear_message()
		ui.show_card_tutorial_arrow(0)
		Global.ui_manager.open_panel(&"tutorial_message", {
			"text": "点击拾取种子包！" if _planted_count == 0 else "点击豌豆射手，再种一颗！",
			"persistent": true,
		})


func _show_first_plant_advice() -> void:
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "干得漂亮！",
		"persistent": true,
	})


func _on_card_picked_up(card_index: int) -> void:
	if card_index == 0 and _planted_count < REQUIRED_PLANT_COUNT:
		_sun_hint_visible = false
		_sun_collected_hint_visible = false
		ui.hide_card_tutorial_arrow(0)
		ui.clear_message()
		# 原版第二次拿起卡片时只清除提示。
		if _planted_count == 1:
			_second_card_hint_generation += 1
			return
		Global.ui_manager.open_panel(&"tutorial_message", {
			"text": "点击草地种下你的种子！",
			"persistent": true,
		})


func _on_sky_sun_spawned(sun: Sun) -> void:
	var sky_sun := get_rule(&"vanilla:sky_sun") as SkySunRule
	if sky_sun.total_spawned_count != 1 or _waves_started or sun.is_collected \
			or not Global.game.player_manager.current_profile.is_first_adventure():
		return
	ui.clear_message()
	_sun_hint_visible = true
	_shown_sun_pickup_hint = true
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "点击收集掉落的阳光！",
		"persistent": true,
	})


func _on_sun_collected(_value: int) -> void:
	if _sun_hint_visible:
		_sun_hint_visible = false
		_show_sun_collected_hint()


func _show_sun_collected_hint() -> void:
	_sun_collected_hint_visible = true
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "继续收集阳光！你需要他们来种下更多的植物！",
		"persistent": true,
	})


func _bind_card_advice() -> void:
	var bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if bank == null or bank.cards.is_empty() or bank.cards[0] == null:
		return
	var card := bank.cards[0]
	card.button.gui_input.connect(_on_tutorial_card_input.bind(card))


func _on_tutorial_card_input(event: InputEvent, card: Card) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_show_seed_bank_card_advice(card)


func _show_seed_bank_card_advice(card: Card) -> void:
	if phase != Phase.Playing or not _shown_sun_pickup_hint or card.enabled \
			or card.is_blocked_by(&"level"):
		return
	var reason: StringName
	var text: String
	if card.is_blocked_by(&"cooldown"):
		reason = &"cooldown"
		text = "再次种下种子需要时间冷却"
	elif card.is_blocked_by(&"affordability"):
		reason = &"affordability"
		text = "你需要更多的阳光才能那样做！"
	else:
		return
	if _shown_card_advice.has(reason):
		return
	_shown_card_advice[reason] = true
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {"text": text, "duration": 5.0})


# 在最后一只僵尸消失的位置生成本关奖励，等待玩家主动领取
func _spawn_level_reward() -> void:
	var dropped_card := drop_card_reward()
	if dropped_card == null:
		return
	dropped_card.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)


func _on_reward_picked_up() -> void:
	if not claim_level_reward():
		return
	await show_reward_and_continue(2)

func _resume_battle() -> void:
	super._resume_battle()
	_bind_card_advice()
	if _waves_started:
		return
	if _sun_collected_hint_visible:
		_show_sun_collected_hint()
		return
	var sky_sun := get_rule(&"vanilla:sky_sun") as SkySunRule
	if _planted_count == 1 and sky_sun.total_spawned_count == 0:
		_show_first_plant_advice()
		return
	if sky_sun.total_spawned_count == 1:
		for entity in board.get_entities(&"collectible"):
			if entity is Sun and not entity.is_collected:
				_on_sky_sun_spawned(entity)
				if _sun_hint_visible:
					return
	var bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if bank != null and not bank.cards.is_empty() and bank.cards[0] != null and bank.cards[0].enabled:
		_on_card_became_ready(0)
