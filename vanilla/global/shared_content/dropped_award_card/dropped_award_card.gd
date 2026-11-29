class_name DroppedAwardCard extends DroppedAward
## 关卡奖励卡牌；卡面负责显示，领取流程由奖励基类维护。

@export var card_root: Node2D

var card_id: StringName
var _card: Card


func _ready() -> void:
	_card = Global.game.card_manager.create_plant_card(card_id, &"classic")
	card_root.add_child(_card)
	_card.hide_tooltip()
	_card.position = Vector2.ZERO
	_card.cost_node.hide()
	_card.cool_down_bar.hide()
	button = _card.button
	super._ready()


func save() -> Dictionary:
	var data := super.save()
	data["card_id"] = card_id
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	card_id = data["card_id"]


func setup(value: StringName) -> void:
	card_id = value


func _play_pickup() -> void:
	Global.audio_manager.play_sfx(&"seed_drop")
	super._play_pickup()
