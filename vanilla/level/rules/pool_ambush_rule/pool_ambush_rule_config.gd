class_name PoolAmbushRuleConfig extends LawnBattleRuleConfig

## 本关从泳池中升起的僵尸数量
@export var zombie_count := 2

func _init() -> void:
	rule_id = &"vanilla:pool_ambush"
