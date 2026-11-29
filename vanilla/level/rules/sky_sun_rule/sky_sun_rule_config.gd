class_name SkySunRuleConfig extends LawnBattleRuleConfig

## 基础掉落间隔
@export var countdown_base: float = 4.25

## 掉落间隔的浮动范围
@export var countdown_range: float = 2.75

## 每掉落一个阳光后增加的基础间隔（秒）
@export var countdown_increasement: float = 0.1

## 最大掉落间隔
@export var countdown_max: float = 9.5

func _init() -> void:
	rule_id = &"vanilla:sky_sun"
