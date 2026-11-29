class_name WaveRuleConfig extends LawnBattleRuleConfig

## 总波数
@export var wave_num: int

## 旗帜波索引（从0开始）
@export var flag_waves: Array[int]

## 生成僵尸的种类 ID
@export var zombie_spawn_types: Array[StringName]

## 出怪抽取模式。无限制模式忽略最早波次，并允许单次抽取超出剩余预算。
@export var spawn_mode: WaveRule.SpawnMode = WaveRule.SpawnMode.Normal

## 冒险和生存默认使用同一组权重。关卡可替换整张表，或覆写个别候选。
@export var spawn_table: WaveSpawnTable = preload("res://vanilla/level/rules/wave_rule/classic_wave_spawns.tres")

@export var spawn_overrides: Dictionary[StringName, ZombieSpawnDefinition] = {}

## 本关在介绍波和最终波保证出现的僵尸
@export var introduced_zombie_type: StringName

## 介绍波的索引（从0开始）
@export var introduced_zombie_wave := -1

## 最后一波是否显示终局提示；生存模式的非最终轮仍发出突袭事件，但不显示终局字幕。
@export var show_final_wave_message := true

## 出怪倍率
@export var zombie_spawn_rate: int = 1

## 首波倒计时
@export var first_wave_countdown := 18.0

## 普通波次的倒计时
@export var normal_wave_countdown := 25.0

## 倒计时的随机波动范围
@export var countdown_range := 6.0

## 旗帜波的倒计时
@export var before_flag_countdown := 45.0

## 关闭后由教程等具体流程调用 begin，不影响其他规则启动。
@export var unlock_yeti_achievement := false

func _init() -> void:
	rule_id = &"vanilla:waves"
