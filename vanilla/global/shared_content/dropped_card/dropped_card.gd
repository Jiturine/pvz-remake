class_name DroppedCard extends Entity
## 掉落在战场中、可由玩家点击拾取的卡牌

## 玩家拿起局内卡包时发出。
signal picked_up(card_id: StringName)

## 承载实际卡牌外观的节点。
@export var card_root: Node2D

## 当前掉落物对应的卡牌 ID。
var card_id: StringName

## 是否已经被玩家拾取。
var is_picked_up := false

var _card: Card

## 配置局内卡包；必须在加入战场前调用。
func setup(p_card_id: StringName) -> void:
	card_id = p_card_id

func _ready() -> void:
	_card = Global.game.card_manager.create_plant_card(card_id, &"classic")
	if _card == null:
		push_error("DroppedCard: 无法创建卡牌 '%s'。" % card_id)
		return
	card_root.add_child(_card)
	_card.position = Vector2.ZERO
	_card.cost_node.hide()
	_card.cool_down_bar.hide()
	_card.card_pressed.connect(collect)
	_update_collection_interaction()

func save() -> Dictionary:
	var data := super.save()
	data["card_id"] = card_id
	data["picked_up"] = is_picked_up
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	card_id = StringName(data.get("card_id", &""))
	is_picked_up = bool(data.get("picked_up", false))

## 拿起卡包；取消种植后可再次领取。
func collect() -> void:
	if is_picked_up:
		return
	is_picked_up = true
	set_expiry_blink(false)
	_update_collection_interaction()
	Global.audio_manager.play_sfx(&"seedlift")
	Global.audio_manager.play_sfx(&"seed_drop")
	picked_up.emit(card_id)

## 返回本掉落物承载的卡牌
func get_card() -> Card:
	return _card

func set_expiry_blink(dimmed: bool) -> void:
	var brightness := 192.0 / 255.0 if dimmed else 1.0
	modulate = Color(brightness, brightness, brightness, modulate.a)

## 玩家取消种植后恢复一次性种子包的点击状态
func reset_collection() -> void:
	if not is_picked_up:
		return
	is_picked_up = false
	_update_collection_interaction()

## 禁用整个卡片的鼠标交互，避免禁用按钮仍挡住卡片背后的种植点击。
func _update_collection_interaction() -> void:
	if _card == null:
		return
	_card.button.disabled = is_picked_up
	_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if is_picked_up \
		else Control.MOUSE_BEHAVIOR_INHERITED
	if is_picked_up:
		_card.hide_tooltip()
