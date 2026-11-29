class_name LawnAlmanacRules extends RefCounted
## 原版条目的开放条件；通用图鉴和 Mod 条目不依赖这张冒险进度表。

const ZOMBIE_START_LEVELS := {
	&"normal_zombie": 1,
	&"flag_zombie": 1,
	&"conehead_zombie": 3,
	&"pole_vaulting_zombie": 6,
	&"buckethead_zombie": 8,
	&"newspaper_zombie": 11,
	&"screen_door_zombie": 13,
	&"football_zombie": 16,
	&"dancing_zombie": 18,
	&"backup_dancer": 18,
	&"ducky_tube_zombie": 21,
	&"snorkel_zombie": 23,
	&"zomboni": 26,
	&"bobsled_zombie": 26,
	&"dolphin_rider_zombie": 28,
	&"jack_in_the_box_zombie": 31,
	&"balloon_zombie": 33,
	&"digger_zombie": 36,
	&"pogo_zombie": 38,
	&"zombie_yeti": 40,
	&"bungee_zombie": 41,
	&"ladder_zombie": 43,
	&"catapult_zombie": 46,
	&"gargantuar": 48,
	&"imp": 48,
	&"zomboss": 50,
}

const SPAWNED_ONLY: Array[StringName] = [&"backup_dancer", &"bobsled_zombie", &"imp"]

static func configure_entry(entry: AlmanacEntry) -> void:
	if entry is AlmanacPlantEntry:
		entry.unlock_rule = _has_plant.bind((entry as AlmanacPlantEntry).card_id)
	elif entry is AlmanacZombieEntry:
		var id := StringName(str(entry.entry_id).trim_prefix("vanilla:"))
		if ZOMBIE_START_LEVELS.has(id):
			entry.unlock_rule = _has_zombie.bind(id)

static func _has_plant(profile: PlayerProfile, card_id: StringName) -> bool:
	return profile != null and profile.unlocks.has(card_id)

## 二元状态以原版条目可见条件为准，不再单独锁定介绍或显示剪影。
static func _has_zombie(profile: PlayerProfile, id: StringName) -> bool:
	if profile == null:
		return false
	var start: int = ZOMBIE_START_LEVELS[id]
	if id == &"zombie_yeti":
		return profile.finished_adventure_count >= 2 \
			or (profile.finished_adventure_count > 0 and profile.adventure_level >= start)
	if profile.finished_adventure_count > 0:
		return true
	return profile.adventure_level >= start and (id not in SPAWNED_ONLY \
		or profile.adventure_level > start or profile.zombie_kill_counts.get(id, 0) > 0)
