class_name RoofAmbushRuleConfig extends LawnBattleRuleConfig

## 空投僵尸数量
@export var zombie_count := 2

func _init() -> void:
	rule_id = &"vanilla:roof_ambush"
