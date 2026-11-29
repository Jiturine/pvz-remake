@abstract class_name ConveyorBeltController extends RefCounted
## 传送带玩法控制器基类

var belt: ConveyorBelt

func _init(p_belt: ConveyorBelt) -> void:
	belt = p_belt


@abstract func update(delta: float) -> void


func save() -> Dictionary:
	return {}


func restore(_data: Dictionary) -> void:
	pass

## 创建一张传送带卡片，返回加入队列的实例
func add_card(card_id: StringName, scenario: StringName = &"classic") -> Card:
	if belt.is_full():
		return null
	var card := Global.game.card_manager.create_plant_card(card_id, scenario)
	if card == null:
		return null
	card.costs_sun = false
	card.cost = 0
	belt.add_card(card)
	return card
