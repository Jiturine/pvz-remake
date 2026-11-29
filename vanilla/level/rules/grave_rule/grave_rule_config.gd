class_name GraveRuleConfig extends LawnBattleRuleConfig

## 开场各列的墓碑数量，数组下标为从 0 开始的列号
@export var initial_graves_by_column := PackedInt32Array()

## 补刷墓碑的列号范围
@export var grave_spawn_columns := Vector2i(4, 8)

## 每次旗帜波前尝试新增的墓碑数
@export var graves_per_flag_wave: int = 0

## 场上墓碑总数上限
@export var max_graves: int = 12

func _init() -> void:
	rule_id = &"vanilla:graves"
