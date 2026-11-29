class_name SeedChooser extends BasePanel
## 关卡前的选卡界面

## 某张卡片被点击时触发，[param card_index] 为卡片编号
signal card_clicked(card_index: int)

## 点击确认按钮时触发
signal confirmed

## 点击模仿者卡片时触发
signal imitater_requested

## 点击查看草坪按钮时触发
signal lawn_view_requested

@export var grid_container: GridContainer

@export var original_card_slot: TextureRect

## 模仿者扩展面板，包含卡槽外框与附加背景。
@export var imitater_add_on: TextureRect

@export var imitater_card_slot: TextureRect

@export var animation_player: AnimationPlayer

@export var lawn_view_button: Button

@export var preview_interaction: ZombiePreviewInteraction

var card_slots: Array[Node]

var cards: Array[Card]

var card_is_selected: Array[bool]

var imitater_card: Card

## 控制查看草坪入口，默认由场景隐藏。
func set_lawn_view_button_visible(show_button: bool) -> void:
	lawn_view_button.visible = show_button

func enter():
	animation_player.play("enter")
	await animation_player.animation_finished
	
func leave():
	animation_player.play("leave")
	await animation_player.animation_finished

func load_all_cards(scenario: StringName, allowed_card_ids: Array[StringName] = []):
	var card_manager := Global.game.card_manager
	var arrangement := card_manager.get_default_arrangement()
	var arranged_ids: Array[StringName] = []
	var indices := arrangement.keys()
	indices.sort()
	for index in indices:
		var card_id: StringName = arrangement[index]
		if allowed_card_ids.is_empty() or card_id in allowed_card_ids:
			arranged_ids.append(card_id)
	# 自定义关卡可以明确提供额外卡牌，原版默认顺序由原有注册保留。
	for card_id in allowed_card_ids:
		if card_id != &"imitater" and card_id not in arranged_ids and card_manager.has_card(card_id):
			arranged_ids.append(card_id)
	var available_cards: Array[Card] = []
	for card_id in arranged_ids:
		var card := card_manager.create_plant_card(card_id, scenario)
		if card != null:
			available_cards.append(card)
	var plant_card_num := available_cards.size()
	if plant_card_num == 0:
		return

	card_slots.append(original_card_slot)
	for i in range(plant_card_num - 1):
		var new_slot = original_card_slot.duplicate()
		grid_container.add_child(new_slot)
		card_slots.append(new_slot)

	for i in range(plant_card_num):
		var card := available_cards[i]
		cards.append(card)
		card_slots[i].add_child(card)
		card.card_pressed.connect(func():
			card_clicked.emit(i)
		)

	card_is_selected.resize(plant_card_num)
	# 一周目首次自由选卡只显示当时已经解锁的卡；空过滤表用于普通完整图鉴
	var allow_imitater := &"imitater" in allowed_card_ids
	imitater_add_on.visible = allow_imitater
	imitater_card_slot.visible = allow_imitater
	imitater_card = card_manager.create_plant_card(&"imitater", scenario) if allow_imitater else null
	# 未解锁模仿者时不创建卡片，也不能向空引用连接信号。
	if imitater_card != null:
		imitater_card_slot.add_child(imitater_card)
		imitater_card.card_pressed.connect(func(): imitater_requested.emit())
	else:
		imitater_add_on.hide()

## 指定卡是否能作为模仿者目标
func can_imitate(index: int) -> bool:
	return index >= 0 and index < cards.size() and cards[index] is NormalCard and not cards[index].is_blocked_by(&"forbidden")

func set_imitater_selected(selected: bool, lock_targets: bool = false) -> void:
	for index in cards.size():
		var card := cards[index]
		if card is NormalCard:
			card.set_blocked(&"selection", card_is_selected[index] and not selected)
			card.set_imitater_washed(selected)
			card.set_blocked(&"imitater_target", selected and lock_targets)

func select_card(index: int):
	card_is_selected[index] = true
	cards[index].set_blocked(&"selection", true)

func deselect_card(index: int):
	card_is_selected[index] = false
	cards[index].set_blocked(&"selection", false)

func _on_confirm_button_pressed():
	confirmed.emit()


func _on_lawn_view_button_pressed() -> void:
	lawn_view_requested.emit()

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"tap")
