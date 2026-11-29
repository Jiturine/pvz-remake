class_name SeedBank extends BasePanel
## 植物卡片槽

## 某张卡片被点击时触发，[param card_index] 为从左往右的卡片编号
signal card_clicked(card_index: int)

## 某张卡片冷却完成时触发，[param card_index] 为从左往右的卡片编号
signal card_cooldown_finished(card_index: int)

var card_slots: Array[Node]

var cards: Array[Card]

@export var sun_target: Marker2D

@export var sun_bank_label: Label

@export var slot_container: HBoxContainer

@export var original_card_slot: TextureRect

@export var animation_player: AnimationPlayer

func save() -> Dictionary:
	var slots: Array[Dictionary] = []
	for card in cards:
		if card == null:
			slots.append({})
		else:
			slots.append(card.save())
	return {"slots": slots}

func restore(data: Dictionary) -> void:
	for card in cards:
		if card != null:
			card.get_parent().remove_child(card)
			card.queue_free()
	cards.fill(null)
	var saved_slots: Array = data.get("slots", [])
	for index in mini(saved_slots.size(), card_slots.size()):
		var slot: Dictionary = saved_slots[index]
		if slot.is_empty():
			continue
		var card := Global.game.card_manager.create_plant_card(StringName(slot["card_id"]), &"classic")
		if card == null:
			continue
		card.restore(slot)
		card_slots[index].add_child(card)
		card.position = Vector2.ZERO
		add_card(card, index)

func enter(instant: bool = false):
	animation_player.play("enter")
	if instant:
		animation_player.seek(animation_player.current_animation_length, true)
		animation_player.pause()

## 进入战斗后随战场暂停，避免设置菜单期间卡片继续计时。
func enable_gameplay_cards() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for card in cards:
		if card:
			card.set_blocked(&"level", false)

func set_max_card_slot(max_card_slot: int):
	card_slots.append(original_card_slot)
	for i in range(max_card_slot - 1):
		var new_slot := original_card_slot.duplicate()
		card_slots.append(new_slot)
		slot_container.add_child(new_slot)

	cards.resize(max_card_slot)

func change_sun(sun: int):
	sun_bank_label.text = str(sun)

func add_card(card: Card, index: int):
	cards[index] = card
	card.card_pressed.connect(func():
		card_clicked.emit(index)
	)
	card.cooldown_finished.connect(func():
		card_cooldown_finished.emit(index)
	)

func remove_card(index: int):
	cards[index] = null

func lower_layer() -> void:
	# 战斗界面高于场地，低于选卡面板、手持预览和菜单。
	layer = 1

# 没有空的则返回-1
func find_first_empty_slot() -> int:
	for i in range(cards.size()):
		if cards[i] == null:
			return i
	return -1

func set_cards_darken_and_disable(duration: float):
	var tweens: Array[Tween]
	for card in cards:
		if card == null:
			continue
		var tween := create_tween()
		tween.tween_method(card.set_background_modulate, Card.enabled_color, Card.disabled_color, duration)
		tween.tween_callback(card.set_blocked.bind(&"level", true))
		tweens.append(tween)
	for tween in tweens:
		await tween.finished
