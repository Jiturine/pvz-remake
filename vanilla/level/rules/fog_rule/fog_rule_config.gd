class_name FogRuleConfig extends LawnBattleRuleConfig

## 迷雾左边界的列索引
@export_range(0, 8) var left_fog_column: int = 5


func _init() -> void:
	rule_id = &"vanilla:fog"
