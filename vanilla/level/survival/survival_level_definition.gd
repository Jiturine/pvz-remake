class_name SurvivalLevelDefinition extends LawnBattleLevelDefinition
## 生存模式一关的定义

## 本关在生存模式选关界面的缩略图
@export var thumbnail: Texture2D

## 解锁本关需要的生存奖杯数。
@export var required_trophies := 0

## 本关目标轮次，0 表示无尽
@export var flag_goal: int = 5

## 每轮的波数
@export var waves_per_round: int = 10

## 首轮出怪种类
@export var first_round_zombies: Array[StringName] = []

## 每轮出怪种类的候选列表
@export var candidate_pool: Array[StringName] = []

func validate() -> PackedStringArray:
	var errors := super.validate()
	if required_trophies < 0:
		errors.append("解锁所需奖杯数不能为负。")
	if flag_goal < 0 or waves_per_round <= 0 or waves_per_round % 10 != 0:
		errors.append("旗帜目标必须非负，每轮波数必须为正的十倍数。")
	if first_round_zombies.is_empty():
		errors.append("生存关必须配置首轮阵容。")
	return errors
