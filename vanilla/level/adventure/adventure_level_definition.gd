class_name AdventureLevelDefinition extends LawnBattleLevelDefinition
## 冒险模式一关的定义

## 冒险进度的编号
@export var level_number: int = 1

## 区域编号
@export var area: int = 1

## 小关编号
@export var sub_level: int = 1

## 完成本关后的奖励
@export var reward: AdventureRewardDefinition

## 用于界面显示的“区域-小关”编号
func get_display_name() -> String:
	return "%d-%d" % [area, sub_level]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if level_number < 1:
		errors.append("冒险关内部编号必须为正数。")
	if area < 1 or sub_level < 1:
		errors.append("冒险关区域与小关编号必须为正数。")
	if reward == null:
		errors.append("冒险关 %s 没有配置奖励。" % get_display_name())
	elif not reward.validate().is_empty():
		errors.append("冒险关 %s 的奖励无效：%s" % [get_display_name(), reward.validate()])
	return errors
