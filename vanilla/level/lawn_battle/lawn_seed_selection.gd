class_name LawnSeedSelection extends RefCounted
## 管理选卡面板与种子栏之间的一次选卡会话

## 选卡完成时触发
signal finished(accepted: bool)

signal almanac_requested(entry_id: StringName)

# 选卡警告返回结果时触发
signal _seed_confirmation_decided(accepted: bool)

var _active := true
var _moving_cards := 0
var _seed_bank: SeedBank
var _chooser: SeedChooser
var _seed_bank_to_chooser_map: Dictionary
var _choosing_imitater_target := false
var _seed_confirmation_validator: Callable
var _seed_warning_callback: Callable
var _seed_confirmation_pending := false
var _seed_confirmation_dialog: Dialog
var _lawn_view_camera: MainGameCamera
var _viewing_lawn := false
var _moving_camera := false
var _lawn_view_message: BasePanel
var _level_ref: WeakRef

func start(bank: SeedBank, allowed_card_ids: Array[StringName], validator: Callable,
		refresh_price: Callable, lawn_view_camera: MainGameCamera = null, level: LawnBattleLevel = null,
		seed_warning_callback := Callable()) -> void:
	_level_ref = weakref(level) if level != null else null
	_seed_bank = bank
	_seed_confirmation_validator = validator
	_seed_warning_callback = seed_warning_callback
	_seed_bank.card_clicked.connect(_on_seed_bank_card_clicked)
	_chooser = Global.ui_manager.open_panel("seed_chooser") as SeedChooser
	if level != null:
		_chooser.preview_interaction.configure(level.zombie_preview, _can_interact_with_preview)
		_chooser.preview_interaction.almanac_requested.connect(almanac_requested.emit)
	_chooser.card_clicked.connect(_on_seed_chooser_card_clicked)
	_chooser.imitater_requested.connect(_on_imitater_requested)
	_chooser.confirmed.connect(_on_seed_chooser_confirmed)
	_lawn_view_camera = lawn_view_camera
	if is_instance_valid(_lawn_view_camera):
		_chooser.set_lawn_view_button_visible(true)
		_chooser.lawn_view_requested.connect(_show_lawn)
	_chooser.load_all_cards(&"classic", allowed_card_ids)
	for card in _chooser.cards:
		if card != null: refresh_price.call(card)
	_refresh_selection_tooltips()
	if level != null:
		for id in level.config.dave_picked_seed_ids:
			for index in _chooser.cards.size():
				if _chooser.cards[index].card_id == id:
					_on_seed_chooser_card_clicked(index)
					break
	_chooser.enter()


func cancel() -> void:
	if not _active:
		return
	_end()
	Global.ui_manager.close_panel(&"seed_chooser")
	_seed_confirmation_decided.emit(false)
	if is_instance_valid(_seed_confirmation_dialog):
		Global.ui_manager.close_panel_instance(_seed_confirmation_dialog)
	_seed_confirmation_dialog = null
	finished.emit(false)


func _end() -> void:
	_active = false
	_chooser.preview_interaction.stop()
	for index in _seed_bank.cards.size():
		var card := _seed_bank.cards[index]
		if card != null:
			var callback := _on_seed_bank_card_clicked.bind(index)
			if card.blocked_pressed.is_connected(callback):
				card.blocked_pressed.disconnect(callback)
			card.set_blocked(&"dave_pick", false)
			card.set_blocked(&"forbidden", false)
			card.hide_tooltip()
	if _viewing_lawn:
		_seed_bank.show()
	Global.remove_input_handler(_on_lawn_view_input)
	_close_lawn_view_message()
	if _chooser.lawn_view_requested.is_connected(_show_lawn):
		_chooser.lawn_view_requested.disconnect(_show_lawn)
	_seed_confirmation_validator = Callable()
	_seed_bank.card_clicked.disconnect(_on_seed_bank_card_clicked)
	_chooser.card_clicked.disconnect(_on_seed_chooser_card_clicked)
	_chooser.imitater_requested.disconnect(_on_imitater_requested)
	_chooser.confirmed.disconnect(_on_seed_chooser_confirmed)


func _can_interact_with_preview() -> bool:
	return _active and not _seed_confirmation_pending and not _viewing_lawn and not _moving_camera \
		and is_instance_valid(_chooser) and _chooser.visible and not _chooser.animation_player.is_playing()


func _show_lawn() -> void:
	if not _active or _seed_confirmation_pending or _moving_cards > 0 or _viewing_lawn:
		return
	_moving_camera = true
	_viewing_lawn = true
	_seed_bank.hide()
	_chooser.hide()
	await _lawn_view_camera.move_back(0.6)
	if not _active:
		return
	_moving_camera = false
	_lawn_view_message = Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "点击以继续",
		"persistent": true,
	})
	Global.add_input_handler(_on_lawn_view_input)


func _on_lawn_view_input(event: InputEvent) -> void:
	if not _active or not _viewing_lawn or _moving_camera or Global.get_tree().paused:
		return
	if not (event is InputEventMouseButton) or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	_chooser.get_viewport().set_input_as_handled()
	_moving_camera = true
	_close_lawn_view_message()
	await _lawn_view_camera.move_to_zombie(0.6)
	if not _active:
		return
	Global.remove_input_handler(_on_lawn_view_input)
	_seed_bank.show()
	_chooser.show()
	_viewing_lawn = false
	_moving_camera = false


func _close_lawn_view_message() -> void:
	if is_instance_valid(_lawn_view_message):
		Global.ui_manager.close_panel_instance(_lawn_view_message)
	_lawn_view_message = null


func _on_seed_bank_card_clicked(card_index: int):
	if not _active or _seed_confirmation_pending or _viewing_lawn or _moving_camera:
		return
	var seed_bank := _seed_bank
	var chooser := _chooser
	var card := seed_bank.cards[card_index]
	if card != null and card.is_blocked_by(&"dave_pick"):
		if _moving_cards > 0:
			return
		card.show_tooltip()
		card.flash_tooltip()
		Global.audio_manager.play_sfx(&"buzzer")
		return
	if card == null or card.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return
	var chooser_index: int = _seed_bank_to_chooser_map.get(card_index, -1)
	if chooser_index == -1:
		return
	Global.audio_manager.play_sfx(&"tap")

	card.reparent(seed_bank)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := seed_bank.create_tween()
	var return_slot := chooser.imitater_card_slot if chooser_index == -2 else chooser.card_slots[chooser_index]
	tween.tween_property(card, "global_position", return_slot.global_position, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_moving_cards += 1
	_refresh_selection_tooltips()
	await tween.finished
	_moving_cards -= 1
	if not _active:
		return
	card.queue_free()
	seed_bank.remove_card(card_index)
	if chooser_index >= 0:
		chooser.deselect_card(chooser_index)
	else:
		_choosing_imitater_target = false
		chooser.set_imitater_selected(false)
	_seed_bank_to_chooser_map.erase(card_index)
	_refresh_selection_tooltips()


func _on_seed_chooser_card_clicked(card_index: int):
	if not _active or _seed_confirmation_pending or _viewing_lawn or _moving_camera:
		return
	var chooser := _chooser
	if _choosing_imitater_target:
		if chooser.can_imitate(card_index):
			_add_imitater_card(card_index)
		return
	if chooser.card_is_selected[card_index]:
		return
	var seed_bank := _seed_bank
	var target_index := seed_bank.find_first_empty_slot()
	if target_index < 0:
		Global.audio_manager.play_sfx(&"buzzer")
		return
	var source_card := chooser.cards[card_index]
	if source_card.is_blocked_by(&"forbidden"):
		return
	var new_card := Global.game.card_manager.create_plant_card(source_card.card_id, &"classic")
	if new_card == null:
		return
	Global.audio_manager.play_sfx(&"tap")
	chooser.select_card(card_index)
	_seed_bank_to_chooser_map[target_index] = card_index
	_move_card_into_bank(new_card, target_index, chooser.card_slots[card_index].global_position)


func _on_imitater_requested() -> void:
	if not _active or _seed_confirmation_pending or _viewing_lawn or _moving_camera:
		return
	var seed_bank := _seed_bank
	var chooser := _chooser
	if _choosing_imitater_target:
		_choosing_imitater_target = false
		Global.audio_manager.play_sfx(&"tap")
		chooser.set_imitater_selected(false)
		return
	if seed_bank.find_first_empty_slot() < 0 or _seed_bank_to_chooser_map.values().has(-2):
		Global.audio_manager.play_sfx(&"buzzer")
		return
	Global.audio_manager.play_sfx(&"tap")
	_choosing_imitater_target = true
	chooser.set_imitater_selected(true)


func _add_imitater_card(chooser_index: int) -> void:
	var chooser := _chooser
	var seed_bank := _seed_bank
	var target_index := seed_bank.find_first_empty_slot()
	var card := Global.game.card_manager.create_imitater_card(
		chooser.cards[chooser_index].card_id, &"classic")
	if target_index < 0 or card == null:
		return
	# 已经选了模仿者要模仿的卡，则保持模仿选择外观，但锁定所有白卡
	# 再次点击模仿者才退出该状态
	Global.audio_manager.play_sfx(&"tap")
	chooser.set_imitater_selected(true, true)
	_seed_bank_to_chooser_map[target_index] = -2
	_move_card_into_bank(card, target_index, chooser.imitater_card_slot.global_position)


func _move_card_into_bank(card: Card, target_index: int, start_position: Vector2) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed_bank.add_child(card)
	card.global_position = start_position
	_seed_bank.add_card(card, target_index)
	var level := _level_ref.get_ref() as LawnBattleLevel if _level_ref != null else null
	if level != null:
		card.set_blocked(&"dave_pick", card.card_id in level.config.dave_picked_seed_ids)
	card.blocked_pressed.connect(_on_seed_bank_card_clicked.bind(target_index))
	var slot := _seed_bank.card_slots[target_index]
	var tween := _seed_bank.create_tween()
	tween.tween_property(card, "global_position", slot.global_position, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_moving_cards += 1
	_refresh_selection_tooltips()
	await tween.finished
	_moving_cards -= 1
	if not _active:
		return
	card.reparent(slot)
	card.position = Vector2.ZERO
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	_refresh_selection_tooltips()


func _on_seed_chooser_confirmed():
	if not _active or _seed_confirmation_pending or _moving_cards > 0 or _viewing_lawn or _moving_camera:
		return
	_seed_confirmation_pending = true
	var warning := _get_seed_confirmation_warning()
	if not warning.is_empty():
		var accepted := await _show_seed_confirmation_warning(warning)
		if not _active or not accepted:
			_seed_confirmation_pending = false
			return
	var chooser := _chooser
	await chooser.leave()
	if not _active:
		return
	_end()
	Global.ui_manager.close_panel("seed_chooser")
	var seed_bank := _seed_bank
	seed_bank.lower_layer()
	_seed_confirmation_validator = Callable()
	_seed_confirmation_pending = false
	finished.emit(true)


func _get_seed_confirmation_warning() -> Dictionary:
	if not _seed_confirmation_validator.is_valid():
		return {}
	var selected_ids: Array[StringName] = []
	for card in _seed_bank.cards:
		if card:
			selected_ids.append(card.card_entity)
	var value: Variant = _seed_confirmation_validator.call(selected_ids)
	return value as Dictionary if value is Dictionary else {}


func _show_seed_confirmation_warning(warning: Dictionary) -> bool:
	_seed_confirmation_dialog = Global.ui_manager.open_panel(&"dialog", {
		"title": warning.get("title", "警告"),
		"content": warning.get("content", ""),
		"button_count": 2,
		"button_text": [warning.get("accept_text", "是"), warning.get("cancel_text", "再次尝试")],
	}) as Dialog
	if _seed_confirmation_dialog == null:
		return true
	_seed_confirmation_dialog.left_button_pressed.connect(func() -> void:
		_seed_confirmation_decided.emit(true)
	, CONNECT_ONE_SHOT)
	_seed_confirmation_dialog.right_button_pressed.connect(func() -> void:
		_seed_confirmation_decided.emit(false)
	, CONNECT_ONE_SHOT)
	var accepted: bool = await _seed_confirmation_decided
	if is_instance_valid(_seed_confirmation_dialog):
		Global.ui_manager.close_panel_instance(_seed_confirmation_dialog)
	_seed_confirmation_dialog = null
	return accepted

func _refresh_selection_tooltips() -> void:
	var level := _level_ref.get_ref() as LawnBattleLevel if _level_ref != null else null
	if level == null:
		return
	var selected: Array[StringName] = []
	for card in _seed_bank.cards:
		if card != null and not card.is_queued_for_deletion():
			selected.append(card.card_entity)
	var all_cards: Array[Card] = _chooser.cards.duplicate()
	all_cards.append_array(_seed_bank.cards)
	for card in all_cards:
		if card == null or card.is_queued_for_deletion():
			continue
		var forbidden := card.card_entity in level.config.forbidden_seed_ids
		card.set_blocked(&"forbidden", forbidden)
		var warning := String(_seed_warning_callback.call(card.card_entity, selected)) if _seed_warning_callback.is_valid() else ""
		card.set_unrecommended(not warning.is_empty() and card in _chooser.cards)
		if forbidden:
			warning = "这关不允许"
		elif card.is_blocked_by(&"dave_pick"):
			warning = "疯狂戴夫的选择"
		card.set_selection_tooltip(warning)
		if _moving_cards > 0:
			card.hide_tooltip()
		else:
			card.show_tooltip()
