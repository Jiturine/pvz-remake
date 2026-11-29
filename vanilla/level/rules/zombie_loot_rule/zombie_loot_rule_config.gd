class_name ZombieLootRuleConfig extends LawnBattleRuleConfig
## 掉落概率使用 0 到 1 的小数，按僵尸掉落倍率放大，并共用一次抽样。

@export var enabled := true

## 掉落花园植物盆栽的概率 
@export_range(0.0, 1.0, 0.000001) var plant_chance := 12.0 / 30000.0

## 掉落巧克力的概率
@export_range(0.0, 1.0, 0.000001) var chocolate_chance := 36.0 / 30000.0

## 掉落钻石的概率
@export_range(0.0, 1.0, 0.000001) var diamond_chance := 14.0 / 30000.0

## 掉落金币的概率
@export_range(0.0, 1.0, 0.000001) var gold_coin_chance := 236.0 / 30000.0

## 掉落银币的概率
@export_range(0.0, 1.0, 0.000001) var silver_coin_chance := 2250.0 / 30000.0

## 掉落盆栽的候选植物
@export var plant_pool: Array[StringName] = []

func _init() -> void:
	rule_id = &"vanilla:zombie_loot"
