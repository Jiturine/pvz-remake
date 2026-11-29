class_name RakeRuleConfig extends LawnBattleRuleConfig

## 钉耙所在列号
@export var column := 7

## 可放置钉耙的行，留空表示全部陆地行
@export var active_rows: Array[int] = []

func _init() -> void:
	rule_id = &"vanilla:rake"
