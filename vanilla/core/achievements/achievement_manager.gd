class_name AchievementManager extends RefCounted
## 成就管理器

## 成就解锁时触发
signal achievement_unlocked(id: StringName)

## 所有已注册的成就
var achievements: Dictionary[StringName, Achievement] = {}

func register_achievement(achievement: Achievement) -> void:
	if achievement == null or achievement.id.is_empty() or achievement.title.strip_edges().is_empty():
		push_error("AchievementManager: 成就必须具有非空 ID 和名称。")
		return
	if achievements.has(achievement.id):
		push_error("AchievementManager: 成就 %s 重复注册。" % achievement.id)
		return
	achievements[achievement.id] = achievement

## 注销只移除定义，保留档案中的记录，供 Mod 重新安装后使用。
func unregister_achievement(id: StringName) -> void:
	achievements.erase(id)

func is_unlocked(id: StringName) -> bool:
	return Global.game.player_manager.current_profile.achievements.has(id)

## 玩法确认条件满足后调用；重复解锁不会写档或再次发出通知。
func unlock(id: StringName) -> void:
	if not achievements.has(id):
		push_error("AchievementManager: 无法解锁未注册成就 %s。" % id)
		return
	var profile := Global.game.player_manager.current_profile
	if profile.achievements.has(id):
		return
	profile.achievements[id] = null
	var error := Global.game.player_manager.save_current_profile()
	if error != OK:
		profile.achievements.erase(id)
		push_error("AchievementManager: 成就保存失败：%s。" % error_string(error))
		return
	achievement_unlocked.emit(id)
