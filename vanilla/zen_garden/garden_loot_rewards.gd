class_name GardenLootRewards extends RefCounted
## 花园战利品掉落辅助逻辑

static func can_drop_plant(profile: PlayerProfile, pending: int) -> bool:
	# 原版随机盆栽只在首次通关之后开放；地上未领取礼盒同样占容量。
	return profile.finished_adventure_count > 0 and GreenHouse.free_slots(profile).size() > pending

static func can_drop_chocolate(profile: PlayerProfile) -> bool:
	return profile.unlocks.has(&"stinky") and int(profile.zen_garden.consumables.get(&"chocolate", 0)) < 10

## 只修改内存并返回回退回调；掉落物统一提交档案与关卡快照。
static func grant_plant(plant_id: StringName, record_id: String, feedings: int) -> Callable:
	var profile := Global.game.player_manager.current_profile
	var slots := GreenHouse.free_slots(profile)
	if slots.is_empty():
		return Callable()
	var record := profile.zen_garden.create_plant(plant_id, &"vanilla:greenhouse", slots.pick_random(),
		ZenGardenData.GrowthStage.Sprout, feedings)
	record.id = record_id
	return func() -> void: profile.zen_garden.remove_plant(record_id)


static func grant_chocolate() -> Callable:
	var profile := Global.game.player_manager.current_profile
	var amount := int(profile.zen_garden.consumables.get(&"chocolate", 0))
	if amount >= 10:
		return Callable()
	var previous_stock := profile.zen_garden.consumables.duplicate()
	profile.zen_garden.consumables[&"chocolate"] = maxi(0, amount) + 1
	return func() -> void: profile.zen_garden.consumables = previous_stock
