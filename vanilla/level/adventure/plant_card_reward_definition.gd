class_name PlantCardRewardDefinition extends AdventureRewardDefinition

@export var card_id: StringName

func validate() -> String:
	var error := super.validate()
	if not error.is_empty():
		return error
	return "植物奖励必须配置卡牌 ID。" if card_id.is_empty() else ""
