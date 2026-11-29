class_name AdventureRewardDefinition extends Resource
## 冒险关卡结算奖励的详细信息

## 奖励的唯一标识符
@export var reward_id: StringName

## 战场上生成的掉落实体 ID
@export var drop_entity_id: StringName

## 详情页标题
@export var title: String

## 详情页奖励名称
@export var display_name: String

## 详情页说明
@export_multiline var description: String

## 普通奖励详情页的继续按钮文字。
@export var continue_text := "下一关"

## 便笺等特殊奖励的详情页背景
@export var background_texture: Texture2D

func get_transition_color() -> Color:
	return Color.WHITE

func validate() -> String:
	if reward_id.is_empty():
		return "reward_id is required"
	if drop_entity_id.is_empty():
		return "drop_entity_id is required"
	if title.strip_edges().is_empty():
		return "奖励标题不能为空。"
	if display_name.strip_edges().is_empty():
		return "奖励名称不能为空。"
	return ""
