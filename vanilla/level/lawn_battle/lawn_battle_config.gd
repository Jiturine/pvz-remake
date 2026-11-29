class_name LawnBattleConfig extends Resource
## 描述一局标准关卡的静态配置，不保存运行时状态。
## 标准关和具体冒险关均可使用；可复用的场地机制放入 rules。

enum CardSupply {
	SeedBank,
	Conveyor,
}

## 本关的供卡方式。
@export var card_supply := CardSupply.SeedBank

## 种子栏是否应用玩家在商店购买的额外卡槽。
@export var apply_purchased_card_slots: bool = true

## 开局进入 PLAYING 时写入经济系统的阳光数。
@export var initial_sun: int

## 每株已存在的同类升级植物增加的价格；0 表示不加价。
@export_range(0, 10000, 1) var upgrade_cost_increment: int = 0

## 本关允许玩家携带的卡槽数量。
@export var max_card_slot_num: int

@export var field_name: StringName = &"frontyard_day"

## 开场地点标题；{player_name} 替换为玩家名，空字符串表示不显示。
@export var location_title: String = "{player_name}的房子"

## 本关正式开战时选择的主音乐段；空值表示沿用当前音乐。
@export var bgm_name: StringName

## 蘑菇种下时是否进入睡眠。它是关卡环境配置而非地图属性，因此同一场地
## 可以用于白天、夜晚或 Mod 组合玩法，而不需要派生新的 Board。
@export var mushrooms_sleep: bool = true

## 选卡时禁止携带的植物；警告仍可悬停查看。
@export var forbidden_seed_ids: Array[StringName] = []

## 戴夫预先挑选且不能撤下的卡片。
@export var dave_picked_seed_ids: Array[StringName] = []

## 地图只决定地形和渲染；天降阳光、墓碑、迷雾等规则在这里独立组合。
@export var rules: Array[LawnBattleRuleConfig] = []
