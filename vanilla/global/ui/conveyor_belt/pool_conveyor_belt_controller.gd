class_name PoolConveyorBeltController extends WeightedConveyorBeltController
## 根据场上与带内睡莲总数调整出卡权重

func get_card_weight(card_id: StringName, current_cards: Array[StringName]) -> int:
	var weight := super.get_card_weight(card_id, current_cards)
	if card_id == &"lilypad":
		var board := Global.get_scene_root() as Board
		var total := current_cards.count(card_id)
		for plant in board.get_entities(&"plant"):
			if plant.entity_id == card_id:
				total += 1
		weight = roundi(lerpf(float(weight), 1.0, clampf(total / 18.0, 0.0, 1.0)))
	return weight
