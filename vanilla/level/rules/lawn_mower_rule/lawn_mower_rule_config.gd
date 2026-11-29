class_name LawnMowerRuleConfig extends LawnBattleRuleConfig

## 正常陆路放置的实体id
@export var entity_id: StringName = &"lawn_mower"

## 已购买泳池清洁车后，在水路使用的实体id
@export var pool_entity_id: StringName = &"pool_cleaner"

## 需要放置小推车的行，留空表示覆盖全部行
@export var active_rows: Array[int] = []

func _init() -> void:
	rule_id = &"vanilla:lawn_mowers"
