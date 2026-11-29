class_name AdventureRewardScene extends Control
## 冒险关卡奖励场景

## 玩家确认奖励并要求继续时发出
signal continued(return_to_menu: bool)

var reward: AdventureRewardDefinition

var level: AdventureLevel

func setup(data: Dictionary) -> void:
	reward = data.get("reward") as AdventureRewardDefinition
	level = data.get("level") as AdventureLevel

func _on_continue_button_pressed() -> void:
	continued.emit(false)

func _on_menu_button_pressed() -> void:
	continued.emit(true)
