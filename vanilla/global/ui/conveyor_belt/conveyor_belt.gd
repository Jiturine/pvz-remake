class_name ConveyorBelt extends BasePanel
## 传送带

## 点击传送带中的卡片时触发，[param index] 表示该卡片是从左向右的第几张
signal card_pressed(card: Card, index: int)

const MAX_CARDS := 10
const CARD_SPACING := 51.0
const CARD_MOVE_SPEED := 25.0
const ENTRY_OFFSET := 515.0
const BELT_FRAME_DURATION := 0.04
const BELT_FRAME_COUNT := 6

## 循环滚动的传送带图像
@export var belt_texture: TextureRect

## 对传送带卡片进行裁剪的容器
@export var card_container: Control

## 提示独立于卡片裁剪区，位置仍跟随各自卡片。
@export var tooltip_container: Control

var cards: Array[Card] = []
var scenario: StringName = &"classic"
var _offsets: Array[float] = []
var _belt_frame := 0
var _belt_frame_time := 0.0

func setup(data: Dictionary) -> void:
	scenario = StringName(data.get("scenario", &"classic"))

## 进入战斗后与种子栏同层，高于场地并低于手持预览。
func lower_layer() -> void:
	layer = 1

func _process(delta: float) -> void:
	_update_belt_animation(delta)
	for index in cards.size():
		_offsets[index] = maxf(_offsets[index] - CARD_MOVE_SPEED * delta, 0.0)
		_update_card_position(index)

func save() -> Dictionary:
	var entries: Array[Dictionary] = []
	for index in cards.size():
		entries.append({
			"offset": _offsets[index],
			"data": cards[index].save(),
		})
	return {
		"scenario": scenario,
		"cards": entries,
		"belt_frame": _belt_frame,
		"belt_frame_time": _belt_frame_time
	}

func restore(data: Dictionary) -> void:
	scenario = StringName(data.get("scenario", &"classic"))
	for card in cards:
		_restore_tooltip_parent(card)
		card_container.remove_child(card)
		card.queue_free()
	cards.clear()
	_offsets.clear()
	for entry in data.get("cards", []):
		var card_data: Dictionary = entry.get("data", {})
		var card := Global.game.card_manager.create_plant_card(StringName(card_data["card_id"]), scenario)
		if card != null:
			card.restore(card_data)
		if card != null and add_card(card):
			_offsets[-1] = float(entry.get("offset", 0.0))
			_update_card_position(cards.size() - 1)
	_belt_frame = int(data.get("belt_frame", 0)) % BELT_FRAME_COUNT
	_belt_frame_time = float(data.get("belt_frame_time", 0.0))

## 从右侧添加一张卡片
func add_card(card: Card, place_on_left: bool = false) -> bool:
	if card == null or is_full():
		return false
	var index := cards.size()
	var offset := 0.0 if place_on_left else ENTRY_OFFSET - CARD_SPACING * index
	if index > 0 and offset < _offsets[index - 1]:
		offset = _offsets[index - 1] + 40.0
	cards.append(card)
	_offsets.append(offset)
	card_container.add_child(card)
	var tooltip_anchor := card.hover_tooltip.get_parent() as Control
	tooltip_anchor.reparent(tooltip_container, false)
	# 卡片被外部直接释放时，也清理独立容器中的提示。
	card.tree_exited.connect(func() -> void:
		if is_instance_valid(tooltip_anchor) and tooltip_anchor.get_parent() == tooltip_container:
			tooltip_anchor.queue_free()
	, CONNECT_ONE_SHOT)
	card.costs_sun = false
	card.set_battle_tooltip()
	card.cost = 0
	card.cost_node.hide()
	card.cool_down_bar.hide()
	card.enable()
	card.card_pressed.connect(func() -> void:
		var current_index := cards.find(card)
		if current_index >= 0:
			card_pressed.emit(card, current_index)
	)
	_update_card_position(index)
	return true

## 移除并返回指定卡片
func remove_card(index: int) -> Card:
	if index < 0 or index >= cards.size():
		return null
	var card := cards[index]
	var old_position := card.position.x
	cards.remove_at(index)
	_offsets.remove_at(index)
	_restore_tooltip_parent(card)
	card_container.remove_child(card)
	for next_index in range(index, cards.size()):
		var base_x := next_index * CARD_SPACING
		_offsets[next_index] = maxf(cards[next_index].position.x - base_x, 0.0)
		_update_card_position(next_index)
	card.position.x = old_position
	return card

## 按当前从左至右的顺序点选一张传送带卡片
func press_card(index: int) -> void:
	if index < 0 or index >= cards.size():
		return
	var card := cards[index]
	if card == null or (not card.enabled and not card.is_blocked_by(&"placement")):
		return
	card_pressed.emit(card, index)

## 返回传送带是否达到容量上限
func is_full() -> bool:
	return cards.size() >= MAX_CARDS

## 返回当前从左至右的卡片 ID
func get_card_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for card in cards:
		result.append(card.card_id)
	return result

func _update_card_position(index: int) -> void:
	cards[index].position = Vector2(index * CARD_SPACING + _offsets[index], 8.0)
	(cards[index].hover_tooltip.get_parent() as Control).position = cards[index].position

## 卡片离开传送带时，将场景原有的提示节点交还卡片管理。
func _restore_tooltip_parent(card: Card) -> void:
	var tooltip_anchor := card.hover_tooltip.get_parent() as Control
	tooltip_anchor.reparent(card, false)
	tooltip_anchor.position = Vector2.ZERO

func _update_belt_animation(delta: float) -> void:
	_belt_frame_time += delta
	while _belt_frame_time >= BELT_FRAME_DURATION:
		_belt_frame_time -= BELT_FRAME_DURATION
		_belt_frame = (_belt_frame + 1) % BELT_FRAME_COUNT
		var atlas := belt_texture.texture as AtlasTexture
		if atlas != null:
			atlas.region.position.y = _belt_frame * 16.0
