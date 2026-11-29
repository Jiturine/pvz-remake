class_name LawnBattleUI extends RefCounted
## 管理战场使用的面板、卡牌状态与种植输入

const CardTooltipContext = preload("res://vanilla/level/lawn_battle/lawn_card_tooltip.gd")

## 结束选卡时触发
signal choose_seed_finished(accepted: bool)

## 要求退出时触发
signal quit_requested

## 要求重新开始关卡时触发
signal restart_requested

signal continue_decided(accepted: bool)

## 某张卡从任一阻塞状态恢复为可拾取时发出
signal card_became_ready(card_index: int)

## 玩家成功拿起一张可用卡片、进入放置状态时发出
signal card_picked_up(card_index: int)
signal seed_bank_card_rejected(card: Card)
signal shovel_picked_up
signal shovel_put_away

var _progress_meter_data: Dictionary = {}
var _continuous_wave_progress := false
var _displayed_wave := -1

var _level_ref: WeakRef
var level: LawnBattleLevel:
	get:
		return _level_ref.get_ref() as LawnBattleLevel

var _seed_selection: LawnSeedSelection
var _preview_almanac: Almanac
var _battle_input: LawnBattleInput
var _conveyor: ConveyorBelt
var _conveyor_show_shovel := true
var _seed_bank_show_shovel := true
var _shovel_attachment: Control

func _init(p_level: LawnBattleLevel):
	_level_ref = weakref(p_level)
	_battle_input = LawnBattleInput.new(p_level)
	_battle_input.card_picked_up.connect(_on_card_picked_up)
	_battle_input.seed_bank_card_rejected.connect(seed_bank_card_rejected.emit)
	_battle_input.shovel_picked_up.connect(shovel_picked_up.emit)
	_battle_input.shovel_put_away.connect(shovel_put_away.emit)
	level.economy.sun_changed.connect(_on_balance_changed)
	level.economy.sun_collection_started.connect(_on_sun_collection_started)
	level.economy.money_changed.connect(_on_money_balance_changed)
	level.economy.money_collection_started.connect(_on_money_collection_started)

func save() -> Dictionary:
	var data := {"current_wave": _displayed_wave, "progress_meter_data": _progress_meter_data}
	var meter := Global.ui_manager.get_panel(&"progress_meter") as ProgressMeter
	if _continuous_wave_progress and meter != null:
		data["wave_progress"] = meter.progress
	var seed_bank := _seed_bank()
	if seed_bank != null:
		data["seed_bank"] = seed_bank.save()
		data["seed_bank_show_shovel"] = _seed_bank_show_shovel
	if is_instance_valid(_conveyor) and not _conveyor.is_queued_for_deletion():
		data["conveyor_belt"] = _conveyor.save()
		data["conveyor_show_shovel"] = _conveyor_show_shovel
	return data

func restore(data: Dictionary) -> void:
	stop()
	_displayed_wave = data["current_wave"]
	_progress_meter_data = data["progress_meter_data"]
	if data.has("seed_bank"):
		var seed_bank := _open_seed_bank(true)
		seed_bank.restore(data["seed_bank"])
		_show_game_menu_button(true)
		_bind_seed_bank(seed_bank)
		_seed_bank_show_shovel = data.get("seed_bank_show_shovel", _legacy_seed_bank_show_shovel())
		seed_bank.lower_layer()
		if _should_show_shovel(_seed_bank_show_shovel):
			show_shovel_bank()
		_setup_level_status(_displayed_wave >= 0)
	elif data.has("conveyor_belt"):
		var conveyor := Global.ui_manager.open_panel(&"conveyor_belt") as ConveyorBelt
		conveyor.restore(data["conveyor_belt"])
		enter_conveyor_game(conveyor, data.get("conveyor_show_shovel", true), true)
	if _continuous_wave_progress and _displayed_wave >= 0:
		var intervals := maxi(int(_progress_meter_data.get("wave_num", 1)) - 1, 1)
		set_wave_progress(float(data.get("wave_progress", float(_displayed_wave) / intervals)))

## 旧战斗存档没有保存普通种子栏的铲子选项。
func _legacy_seed_bank_show_shovel() -> bool:
	return level.definition == null or level.definition.id not in [
		&"adventure_01_01", &"adventure_01_02", &"adventure_01_03", &"adventure_01_04",
		&"adventure_02_05", &"adventure_04_05",
	]

func _should_show_shovel(requested: bool) -> bool:
	var profile := Global.game.player_manager.current_profile
	return profile != null and profile.unlocks.has(&"shovel") and requested

## 开始选卡逻辑
func show_seed_selection(allowed_card_ids: Array[StringName] = [],
		confirmation_validator := Callable(), lawn_view_camera: MainGameCamera = null,
		seed_warning_callback := Callable()) -> void:
	if _seed_selection != null:
		_seed_selection.cancel()
	_seed_selection = LawnSeedSelection.new()
	_seed_selection.finished.connect(_on_seed_selection_finished, CONNECT_ONE_SHOT)
	_seed_selection.almanac_requested.connect(_show_preview_almanac)
	_seed_selection.start(_open_seed_bank(), allowed_card_ids, confirmation_validator,
		_refresh_card_price, lawn_view_camera, level,
		seed_warning_callback if seed_warning_callback.is_valid() else level.get_seed_warning)
	_show_game_menu_button()


func _on_seed_selection_finished(accepted: bool) -> void:
	_seed_selection.almanac_requested.disconnect(_show_preview_almanac)
	_seed_selection = null
	choose_seed_finished.emit(accepted)


func _show_preview_almanac(entry_id: StringName) -> void:
	if _seed_selection == null or is_instance_valid(_preview_almanac) \
			or Global.game.almanac_manager.get_entry(entry_id) == null:
		return
	Global.audio_manager.play_sfx(&"tap")
	_preview_almanac = Global.ui_manager.open_panel(&"almanac", {"page": &"zombie", "entry_id": entry_id}) as Almanac


func _on_card_picked_up(card_index: int) -> void:
	card_picked_up.emit(card_index)

## 用关卡指定的固定卡组建立种子栏，跳过选卡界面
func show_fixed_cards(card_ids: Array[StringName]) -> void:
	var seed_bank := _open_seed_bank()
	for index in mini(card_ids.size(), seed_bank.card_slots.size()):
		var card := Global.game.card_manager.create_plant_card(
			card_ids[index], &"classic",
		)
		if card == null:
			continue
		seed_bank.card_slots[index].add_child(card)
		card.position = Vector2.ZERO
		seed_bank.add_card(card, index)
	seed_bank.lower_layer()
	_show_game_menu_button()

## 显示地点标题
func show_location_title(title_template: String) -> void:
	Global.ui_manager.close_panel(&"location_title")
	if title_template.is_empty():
		return
	var player_name := Global.game.player_manager.current_profile.display_name
	var text := title_template.replace("{player_name}", player_name)
	Global.ui_manager.open_panel(&"location_title", {"text": text})

## 让指定卡片播放原版就绪闪光
func flash_card(card_index: int) -> void:
	var seed_bank := _seed_bank()
	if seed_bank != null and card_index >= 0 and card_index < seed_bank.cards.size():
		var card := seed_bank.cards[card_index]
		if card != null:
			card.play_ready_flash()

## 在指定卡片下显示教程箭头
func show_card_tutorial_arrow(card_index: int) -> void:
	var seed_bank := _seed_bank()
	if seed_bank != null and card_index >= 0 and card_index < seed_bank.cards.size():
		var card := seed_bank.cards[card_index]
		if card != null:
			card.show_tutorial_arrow()

## 移除指定卡片下的教程箭头
func hide_card_tutorial_arrow(card_index: int) -> void:
	var seed_bank := _seed_bank()
	if seed_bank != null and card_index >= 0 and card_index < seed_bank.cards.size():
		var card := seed_bank.cards[card_index]
		if card != null:
			card.hide_tutorial_arrow()

## 清除教程提示
func clear_message() -> void:
	Global.ui_manager.close_panel(&"tutorial_message")


func darken_seed_bank_cards(duration: float):
	var seed_bank := _seed_bank()
	if seed_bank != null:
		await seed_bank.set_cards_darken_and_disable(duration)


func ready_set_plant():
	var game_rewind := Global.ui_manager.open_panel("game_rewind") as GameRewind
	await game_rewind.ready_set_plant()
	Global.ui_manager.close_panel("game_rewind")


func show_huge_wave_warning() -> void:
	_play_game_rewind(&"approaching")


func show_final_wave_message() -> void:
	_play_game_rewind(&"final_wave")


func _play_game_rewind(animation: StringName) -> void:
	var game_rewind := Global.ui_manager.open_panel(&"game_rewind") as GameRewind
	if game_rewind == null:
		return
	match animation:
		&"approaching": await game_rewind.approaching()
		&"final_wave": await game_rewind.final_wave()
	if Global.ui_manager.get_panel(&"game_rewind") == game_rewind:
		Global.ui_manager.close_panel_instance(game_rewind)


## 仅在普通种子栏的新局开始时调用；读档和生存轮间沿用各自的冷却状态。
func initialize_card_cooldowns() -> void:
	var bank := _seed_bank()
	if bank == null:
		return
	for card in bank.cards:
		if card != null:
			card.start_cooldown(card.initial_cool_down)


func enter_game(show_shovel: bool = true, show_coin_bank: bool = true):
	_bind_seed_bank(_seed_bank())
	_seed_bank_show_shovel = show_shovel
	if _should_show_shovel(show_shovel):
		show_shovel_bank()
	_setup_level_status(_displayed_wave >= 0)
	if show_coin_bank:
		_open_coin_bank()


func _bind_seed_bank(bank: SeedBank) -> void:
	bank.enable_gameplay_cards()
	if not bank.card_clicked.is_connected(_battle_input.pick_seed_bank_card):
		bank.card_clicked.connect(_battle_input.pick_seed_bank_card)
		bank.card_cooldown_finished.connect(_on_card_cooldown_finished)
		level.board.plant_grid_changed.connect(_on_plant_grid_changed)
	_battle_input.bind_cards(bank)
	_on_balance_changed(level.economy.current_sun)
	for card in bank.cards:
		if card != null:
			card.show_tooltip()


func _unbind_seed_bank() -> void:
	var bank := _seed_bank()
	if is_instance_valid(bank) and bank.card_clicked.is_connected(_battle_input.pick_seed_bank_card):
		bank.card_clicked.disconnect(_battle_input.pick_seed_bank_card)
		bank.card_cooldown_finished.disconnect(_on_card_cooldown_finished)
	if is_instance_valid(level.board) and level.board.plant_grid_changed.is_connected(_on_plant_grid_changed):
		level.board.plant_grid_changed.disconnect(_on_plant_grid_changed)


## 返回玩家当前是否正拿着卡片进行种植。
func is_plant_placement_active() -> bool:
	return _battle_input.is_plant_placement_active()

#endregion

func update_wave_progress(wave: int):
	var meter := Global.ui_manager.get_panel("progress_meter") as ProgressMeter
	if meter != null:
		meter.raise_flag(wave)
		if not _continuous_wave_progress:
			meter.progress = float(wave + 1) / meter.wave_num


func set_wave_progress(fraction: float) -> void:
	var meter := Global.ui_manager.get_panel(&"progress_meter") as ProgressMeter
	if meter != null:
		meter.progress = maxf(meter.progress, fraction)


func on_wave_started(wave: int) -> void:
	_displayed_wave = wave
	# 原版 mProgressMeterWidth 在第一波生成后才开始增长；此时进度条出现，
	# 关卡名立即从右下角移到进度条左侧。
	show_progress_meter()
	update_wave_progress(wave)


func stop():
	level.remove_process_handler(_refresh_conveyor_tooltips)
	level.remove_process_handler(_update_shovel_layout)
	_shovel_attachment = null
	_unbind_seed_bank()
	_battle_input.stop()
	if is_instance_valid(_preview_almanac):
		Global.ui_manager.close_panel_instance(_preview_almanac)
	_preview_almanac = null
	if _seed_selection != null:
		_seed_selection.cancel()
	clear_message()
	Global.ui_manager.close_panel(&"location_title")
	Global.ui_manager.close_panel(&"conveyor_belt")
	_conveyor = null
	for panel_name in [&"seed_bank", &"shovel_bank", &"coin_bank", &"seed_chooser", &"game_menu_button", &"options_menu_in_game", &"progress_meter", &"level_title", &"game_rewind"]:
		Global.ui_manager.close_panel(panel_name)


func show_defeat_overlay() -> void:
	var rewind := Global.ui_manager.open_panel(&"game_rewind") as GameRewind
	rewind.layer = 100
	Global.audio_manager.play_sfx(&"scream")
	await rewind.zombies_won()


## 失败不允许续存；面板注销仍交由 UIManager。
func show_defeat_dialog() -> void:
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": "游戏结束",
		"button_count": 1,
		"button_text": "再次尝试",
	}) as Dialog
	dialog.layer = 101
	dialog.single_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		restart_requested.emit()
	)


func _seed_bank() -> SeedBank:
	return Global.ui_manager.get_panel("seed_bank") as SeedBank


func _open_seed_bank(instant: bool = false) -> SeedBank:
	var seed_bank := Global.ui_manager.open_panel("seed_bank") as SeedBank
	seed_bank.change_sun(level.economy.current_sun)
	seed_bank.enter(instant)
	var max_card_slots := level.config.max_card_slot_num
	if level.config.apply_purchased_card_slots:
		max_card_slots += int(Global.game.player_manager.current_profile.unlocks.get(&"packet_upgrade", 0))
	seed_bank.set_max_card_slot(mini(max_card_slots, 10))
	return seed_bank


func _open_coin_bank() -> CoinBank:
	var bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	if bank == null:
		bank = Global.ui_manager.open_panel(&"coin_bank", {"persistent": false, "display_duration": 10.0}) as CoinBank
	return bank


func _on_money_collection_started(coin: CurrencyCollectible) -> void:
	var bank := _open_coin_bank()
	var movement_comp := Component.require_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent
	movement_comp.collect_target = bank.collect_target.global_position
	bank.show_amount(level.economy.current_money)


func _on_money_balance_changed(value: int) -> void:
	var bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	if bank:
		bank.show_amount(value)


## 显式展示跟随种子栏的铲子；教学可直接调用，普通战斗仍先检查开放条件。
func show_shovel_bank() -> void:
	_seed_bank_show_shovel = true
	_open_shovel_bank(_seed_bank().get_node("PanelContainer") as Control)


# 打开铲子栏位，跟随 [param attachment] 定位
func _open_shovel_bank(attachment: Control) -> void:
	_shovel_attachment = attachment
	# 容器首帧排版也会改变宽度，须在绘制前同步铲子，而不是等下一次 process。
	var update_layout := _update_shovel_layout.bind(0.0)
	if not attachment.resized.is_connected(update_layout):
		attachment.resized.connect(update_layout)
	var shovel_bank := Global.ui_manager.open_panel("shovel_bank") as ShovelBank
	shovel_bank.shovel_clicked.connect(_battle_input.toggle_shovel)
	level.add_process_handler(_update_shovel_layout)
	_update_shovel_layout(0.0)

func _update_shovel_layout(_delta: float) -> void:
	var shovel_bank := Global.ui_manager.get_panel(&"shovel_bank") as ShovelBank
	if not is_instance_valid(_shovel_attachment) or shovel_bank == null:
		return
	var parent_layer := _shovel_attachment.get_parent() as CanvasLayer
	if parent_layer != null:
		shovel_bank.layer = parent_layer.layer
	shovel_bank.background.global_position = _shovel_attachment.global_position \
		+ Vector2(_shovel_attachment.size.x + 5.0, 0.0)

func configure_progress_meter(data: Dictionary, continuous_wave_progress := false) -> void:
	_progress_meter_data = data
	_continuous_wave_progress = continuous_wave_progress


func set_displayed_wave(wave: int) -> void:
	_displayed_wave = wave


func show_progress_meter() -> void:
	_setup_progress_meter()
	var title := Global.ui_manager.get_panel(&"level_title") as LevelTitle
	if title != null:
		title.set_progress_meter_visible(true)


func _setup_progress_meter():
	var meter := Global.ui_manager.get_panel(&"progress_meter") as ProgressMeter
	if meter == null:
		Global.ui_manager.open_panel(&"progress_meter", _progress_meter_data)


func _setup_level_status(show_meter: bool) -> void:
	var title := Global.ui_manager.open_panel(&"level_title") as LevelTitle
	if title != null:
		title.set_title(level.get_level_title())
		title.set_progress_meter_visible(show_meter)
	if show_meter:
		_setup_progress_meter()
		update_wave_progress(_displayed_wave)


func _show_game_menu_button(instant: bool = false):
	var button := Global.ui_manager.open_panel("game_menu_button") as GameMenuButton
	button.enter(instant)
	button.pressed.connect(func():
		if Global.ui_manager.get_panel("options_menu_in_game") == null:
			_show_options_menu_in_game()
	)


func _show_options_menu_in_game():
	var menu := Global.ui_manager.open_panel("options_menu_in_game") as OptionsMenuInGame
	menu.resume.connect(func() -> void:
		Global.unpause()
	)
	menu.restart.connect(func():
		var dialog := Global.ui_manager.open_panel("dialog", {
			"title": "重新开始本关？",
			"content": "你想要重新尝试本关吗？",
			"button_count": 2,
			"button_text": ["重新开始", "取消"]
		}) as Dialog
		dialog.left_button_pressed.connect(func():
			Global.ui_manager.close_panel_instance(dialog)
			restart_requested.emit()
		)
		dialog.right_button_pressed.connect(func(): Global.ui_manager.close_panel_instance(dialog))
	)
	menu.back_to_main_menu.connect(func():
		var content := "你想返回主菜单吗？"
		if level.can_save_progress():
			content += "\n你的游戏进度将被保存。"
		var dialog := Global.ui_manager.open_panel("dialog", {
			"title": "离开游戏？",
			"content": content,
			"button_count": 2,
			"button_text": ["离开", "取消"]
		}) as Dialog
		dialog.left_button_pressed.connect(func():
			Global.ui_manager.close_panel_instance(dialog)
			quit_requested.emit()
		)
		dialog.right_button_pressed.connect(func(): Global.ui_manager.close_panel_instance(dialog))
	)
	Global.pause()


func show_continue_dialog() -> bool:
	var dialog := Global.ui_manager.open_panel("dialog", {
		"title": "继续游戏？",
		"content": "你想要继续现在的游戏吗？还是重新开始这一关卡？",
		"button_count": 2,
		"button_text": ["继续", "取消"]
	}) as Dialog
	dialog.left_button_pressed.connect(func():
		Global.ui_manager.close_panel_instance(dialog)
		continue_decided.emit(true)
	, CONNECT_ONE_SHOT)
	dialog.right_button_pressed.connect(func():
		Global.ui_manager.close_panel_instance(dialog)
		continue_decided.emit(false)
	, CONNECT_ONE_SHOT)
	return await continue_decided



func begin_external_card_placement(card: Card, consumed: Callable, cancelled := Callable()) -> void:
	_battle_input.begin_external_card_placement(card, consumed, cancelled)


func cancel_active_placement() -> void:
	_battle_input.cancel_active_placement()


func enter_conveyor_game(conveyor: ConveyorBelt, show_shovel: bool = true, instant: bool = false) -> void:
	_conveyor = conveyor
	_conveyor_show_shovel = show_shovel
	conveyor.lower_layer()
	_show_game_menu_button(instant)
	_battle_input.bind_cards(null, conveyor)
	level.add_process_handler(_refresh_conveyor_tooltips)
	if _should_show_shovel(show_shovel):
		_open_shovel_bank(conveyor.get_node("Background") as Control)
	_setup_level_status(_displayed_wave >= 0)

func _on_balance_changed(value: int):
	var seed_bank := _seed_bank()
	if seed_bank == null:
		return
	seed_bank.change_sun(value)
	for card_index in seed_bank.cards.size():
		_update_card_affordability(card_index)

func _on_card_cooldown_finished(card_index: int) -> void:
	_update_card_affordability(card_index, true)

func _update_card_affordability(card_index: int, cooldown_just_finished := false) -> void:
	var seed_bank := _seed_bank()
	if seed_bank == null or card_index < 0 or card_index >= seed_bank.cards.size():
		return
	var card := seed_bank.cards[card_index]
	if card == null:
		return
	var was_enabled := card.enabled
	_refresh_card_price(card)
	var affordable := level.economy.current_sun >= card.cost
	card.set_blocked(&"affordability", not affordable)
	card.set_battle_tooltip(CardTooltipContext.battle_warning(card, level))
	if card.enabled and (cooldown_just_finished or not was_enabled):
		card.play_ready_flash()
		card_became_ready.emit(card_index)

func _on_plant_grid_changed(_coord: Vector2i) -> void:
	var bank := _seed_bank()
	if bank != null:
		for index in bank.cards.size():
			_update_card_affordability(index)

func _refresh_card_price(card: Card) -> void:
	card.set_displayed_cost(level.economy.quote_card(card, level.board, level.config.upgrade_cost_increment))

func _on_sun_collection_started(sun: Sun):
	var seed_bank := _seed_bank()
	var movement_comp := Component.require_comp(sun, SunMovementComponent) as SunMovementComponent
	if seed_bank != null:
		movement_comp._collect_target = seed_bank.sun_target.global_position

func _refresh_conveyor_tooltips(_delta: float) -> void:
	if not is_instance_valid(_conveyor):
		return
	for card in _conveyor.cards:
		if card != null and card.hover_tooltip.visible:
			card.set_battle_tooltip(CardTooltipContext.battle_warning(card, level))
