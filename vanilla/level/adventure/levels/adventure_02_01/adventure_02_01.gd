class_name Adventure0201 extends AdventureLevel
## 冒险模式 2-1

const INTRO_DIALOGUE: Array[String] = [
	"晚上好， %s。",
	"那些僵尸不会减弱攻势吧？",
	"你会注意到和僵尸作战在夜间不同于白天之处。",
	"首先，你不能从天上得到阳光。",
	"但你仍可以通过向日葵来获得阳光。",
	"并且你很幸运，你得到了小喷菇。",
	"尽可能多地种植这些蘑菇吧，你会挺过去的。",
]

var _coin_advice_shown := false

func save() -> Dictionary:
	var data := super.save()
	if data.is_empty():
		return data
	data["coin_advice_shown"] = _coin_advice_shown
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_coin_advice_shown = data.get("coin_advice_shown", false)

func _setup(battle_board: Board, settings: LawnBattleConfig) -> void:
	super._setup(battle_board, settings)
	if _is_exiting():
		return
	economy.money_collection_started.connect(_on_money_collection_started)

func run() -> void:
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	var battle_board := await open_battle_field(adventure_definition.battle_config)
	if not battle_board is FrontyardNight:
		return
	_setup(battle_board, adventure_definition.battle_config)
	if _is_exiting():
		return
	initialize_adventure_rules()

	var dialogue := INTRO_DIALOGUE.duplicate()
	dialogue[0] = dialogue[0] % Global.game.player_manager.current_profile.display_name
	await show_crazy_dave_dialogue(dialogue)
	if _is_exiting(): return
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

func _on_money_collection_started(coin: CurrencyCollectible) -> void:
	if _coin_advice_shown or phase != Phase.Playing \
			or not Global.game.player_manager.current_profile.is_first_adventure() \
			or coin.entity_id not in [&"coin_silver", &"coin_gold"]:
		return
	_coin_advice_shown = true
	ui.clear_message()
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "存钱来买更酷的道具吧！",
		"persistent": false,
	})

func _spawn_level_reward() -> void:
	var dropped := drop_card_reward()
	if dropped:
		dropped.picked_up.connect(_on_reward_picked_up, CONNECT_ONE_SHOT)

func _on_reward_picked_up() -> void:
	if claim_level_reward():
		await show_reward_and_continue(12)
