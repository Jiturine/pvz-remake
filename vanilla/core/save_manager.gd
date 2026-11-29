class_name SaveManager extends RefCounted
## 关卡快照保存的接口

func save(slot_name: String, level: Level) -> Error:
	var level_data := level.save()
	if level_data.is_empty(): return ERR_INVALID_DATA
	if level is LawnBattleLevel:
		var error := (level as LawnBattleLevel).battle_statistics.flush()
		if error != OK:
			return error
	var data := {
		"timestamp": Time.get_unix_time_from_system(),
		"profile_id": _profile_id(),
		"level": level_data,
	}
	var store: Storage.DataStore = Global.game.storage.open_save(&"vanilla", _profile_id(), slot_name)
	if store == null:
		push_error("快照保存失败：%s" % slot_name)
		return ERR_INVALID_PARAMETER
	return store.save(data)

## 玩家归属无效时，由 Storage 尝试备份。
func restore(slot_name: String) -> Dictionary:
	var store: Storage.DataStore = Global.game.storage.open_save(&"vanilla", _profile_id(), slot_name)
	if store == null:return {}
	store.validator = func(data: Dictionary) -> bool:
		return StringName(data.get("profile_id", "")) == _profile_id()
	return store.load()

func delete(slot_name: String) -> void:
	var error: Error = Global.game.storage.delete_save(_profile_id(), slot_name)
	if error != OK:
		push_error("删除快照槽位失败：%s（%s）" % [slot_name, error_string(error)])

func list_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for id in Global.game.storage.list_saves(&"vanilla", _profile_id()):
		slots.append({"slot_name": str(id)})
	return slots

func _profile_id() -> StringName:
	return Global.game.player_manager.current_profile.profile_id
