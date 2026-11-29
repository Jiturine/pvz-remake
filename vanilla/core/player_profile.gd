class_name PlayerProfile extends RefCounted
## 保存跨关卡长期存在的玩家档案

## UUID 同时作为档案目录名，改名不改变身份。
var profile_id: StringName = _new_uuid()
var display_name := "玩家"

## 下一次应进入的一周目冒险关编号。
var adventure_level: int = 1

## 已完成冒险模式的次数；零表示仍处于首次冒险。
var finished_adventure_count: int = 0

## 玩家持有的钱币总额
var coins: int = 0

## 钉耙剩余可布置次数。
var rake_uses: int = 0

## 已解锁内容；键存在即表示解锁，值可保存该内容的额外信息。
var unlocks: Dictionary[StringName, Variant] = {&"peashooter": true}

## 各僵尸实体 ID 对应的累计击杀数，保留暂未加载的 Mod 记录。
var zombie_kill_counts: Dictionary[StringName, int] = {}

## 允许查看全部图鉴，独立于真实进度和统计；关闭后恢复各条目的开放规则。
var almanac_unlock_all := false

## 已达成成就，键存在即表示达成；Mod 定义缺失时仍保留记录。
var achievements: Dictionary[StringName, Variant] = {}

## 商品 ID 对应持久状态；amount 为持有数量，其余字段由具体玩法维护。
var store_item_states: Dictionary[StringName, Dictionary] = {}

## 已完成的一次性教程或介绍 ID。
var completed_tutorials: Dictionary[StringName, bool] = {}

## 智慧树累计高度
var tree_height := 0

## 冒险开场种子槽推销累计拒绝次数。
var packet_upgrade_declines := 0

var zen_garden := ZenGardenData.new()

## 生存关ID对应历史最高旗帜数；普通与困难同时用于判定奖杯解锁。
var survival_records: Dictionary[StringName, int] = {}

static func _new_uuid() -> StringName:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	return StringName("%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)])

## 返回是否为首次冒险流程。
func is_first_adventure() -> bool:
	return finished_adventure_count == 0

## 将档案转换为不含对象引用的可序列化字典。
func save() -> Dictionary:
	return {
		"display_name": display_name,
		"adventure_level": adventure_level,
		"finished_adventure_count": finished_adventure_count,
		"coins": coins,
		"rake_uses": rake_uses,
		"unlocks": unlocks.duplicate(true),
		"zombie_kill_counts": zombie_kill_counts.duplicate(),
		"almanac_unlock_all": almanac_unlock_all,
		"achievements": achievements.duplicate(true),
		"store_item_states": store_item_states.duplicate(true),
		"completed_tutorials": completed_tutorials.duplicate(),
		"tree_height": tree_height,
		"packet_upgrade_declines": packet_upgrade_declines,
		"zen_garden": zen_garden.save(),
		"survival_records": survival_records.duplicate(),
	}

## 从当前版本的数据字典恢复档案。
func restore(data: Dictionary) -> void:
	display_name = data.display_name
	adventure_level = data.adventure_level
	finished_adventure_count = data.finished_adventure_count
	coins = data.coins
	rake_uses = int(data.get("rake_uses", 0))
	unlocks = data.unlocks.duplicate(true)
	zombie_kill_counts.assign(data.get("zombie_kill_counts", {}))
	almanac_unlock_all = bool(data.get("almanac_unlock_all", false))
	var empty_achievements: Dictionary[StringName, Variant] = {}
	achievements = data.get("achievements", empty_achievements).duplicate(true)
	store_item_states = data.store_item_states.duplicate(true)
	completed_tutorials = data.completed_tutorials.duplicate()
	tree_height = data.tree_height
	packet_upgrade_declines = int(data.get("packet_upgrade_declines", 0))
	zen_garden.restore(data.zen_garden)
	survival_records = data.survival_records.duplicate()
