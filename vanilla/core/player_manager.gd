class_name PlayerManager extends RefCounted
## 玩家管理器。

## 切换玩家档案时触发
signal profile_changed

## 当前档案的统计数据发生变化。
signal statistics_changed

## 当前选中的玩家档案。
var current_profile: PlayerProfile

## 无已保存档案时等待首次命名，不将临时档案写入磁盘。
var needs_initial_name := false

## 战斗绑定自己的档案，避免切换玩家后把旧战斗记入新档案。
func record_zombie_kill(entity_id: StringName, profile: PlayerProfile) -> void:
	profile.zombie_kill_counts[entity_id] = profile.zombie_kill_counts.get(entity_id, 0) + 1
	if profile == current_profile:
		statistics_changed.emit()

## 读取所有玩家档案列表
func list_profiles() -> Array[PlayerProfile]:
	var result: Array[PlayerProfile] = []
	var directories: Array[StringName] = Global.game.storage.list_profiles(&"vanilla")
	for id in directories:
		var profile := _read_profile(StringName(id))
		if profile != null:
			result.append(current_profile if current_profile and current_profile.profile_id == profile.profile_id else profile)
	result.sort_custom(func(a: PlayerProfile, b: PlayerProfile): return a.display_name.naturalnocasecmp_to(b.display_name) < 0)
	if current_profile and not needs_initial_name:
		result = result.filter(func(p: PlayerProfile): return p.profile_id != current_profile.profile_id)
		result.push_front(current_profile)
	return result

## 加载上次游戏所在的玩家档案
func load_last_profile() -> void:
	current_profile = null
	needs_initial_name = false
	var selection: Dictionary = Global.game.storage.open_global(&"vanilla").load()
	var id := StringName(selection.get("selected_profile_id", ""))
	current_profile = _read_profile(id) if _valid_profile_id(id) else null
	if current_profile == null:
		var profiles := list_profiles()
		needs_initial_name = profiles.is_empty()
		current_profile = profiles[0] if not needs_initial_name else PlayerProfile.new()

## 切换到某个玩家档案
func select_profile(id: StringName) -> Error:
	var exists := false
	for profile in list_profiles():
		if profile.profile_id == id: exists = true
	if not exists: return ERR_DOES_NOT_EXIST
	var error := save_current_profile()
	if error != OK: return error
	var previous := current_profile
	load_profile(id)
	var store: Storage.DataStore = Global.game.storage.open_global(&"vanilla")
	var selection := store.load()
	selection["selected_profile_id"] = id
	error = store.save(selection)
	if error != OK:
		current_profile = previous
		return error
	profile_changed.emit()
	return OK

## 返回校验消息；空字符串表示名称合法。
func validate_name(value: String, except_id: StringName = &"") -> String:
	if value.strip_edges().is_empty(): return "请输入你的名字："
	for profile in list_profiles():
		if profile.profile_id != except_id and profile.display_name.nocasecmp_to(value.strip_edges()) == 0:
			return "这个名字已经有人使用了。"
	return ""

## 创建新的玩家档案
func create_profile(value: String) -> Error:
	if list_profiles().size() >= 8 or not validate_name(value).is_empty(): return ERR_INVALID_PARAMETER
	if needs_initial_name:
		var previous_name := current_profile.display_name
		current_profile.display_name = value.strip_edges()
		needs_initial_name = false
		var first_error := save_current_profile()
		if first_error != OK:
			current_profile.display_name = previous_name
			needs_initial_name = true
			return first_error
		return select_profile(current_profile.profile_id)
	var error := save_current_profile()
	if error != OK: return error
	var previous := current_profile
	current_profile = PlayerProfile.new()
	current_profile.display_name = value.strip_edges()
	error = save_current_profile()
	var id := current_profile.profile_id
	current_profile = previous
	if error != OK: return error
	return select_profile(id)

## 重命名玩家档案
func rename_profile(id: StringName, value: String) -> Error:
	if not validate_name(value, id).is_empty(): return ERR_INVALID_PARAMETER
	for profile in list_profiles():
		if profile.profile_id != id: continue
		var previous_name := profile.display_name
		profile.display_name = value.strip_edges()
		var error: Error = Global.game.storage.open_profile(&"vanilla", id).save(profile.save())
		if error != OK: profile.display_name = previous_name
		if error == OK: profile_changed.emit()
		return error
	return ERR_DOES_NOT_EXIST

## 删除档案(移入回收目录)，连同局内存档一起保留。
func archive_profile(id: StringName) -> Error:
	var profiles := list_profiles()
	if profiles.size() <= 1: return ERR_UNAVAILABLE
	var found := false
	for profile in profiles:
		if profile.profile_id == id: found = true
	if not found: return ERR_DOES_NOT_EXIST
	if current_profile.profile_id == id:
		for profile in profiles:
			if profile.profile_id != id:
				var error := select_profile(profile.profile_id)
				if error != OK: return error
				break
	var error: Error = Global.game.storage.archive_profile(id)
	if error == OK: profile_changed.emit()
	return error

## 读取指定档案；不存在或损坏时返回同 ID 的新档案。
func load_profile(profile_id: StringName) -> PlayerProfile:
	if not _valid_profile_id(profile_id): return null
	current_profile = _read_profile(profile_id)
	if current_profile == null:
		current_profile = PlayerProfile.new()
		current_profile.profile_id = profile_id
	return current_profile

func _read_profile(id: StringName) -> PlayerProfile:
	var data: Dictionary = Global.game.storage.open_profile(&"vanilla", id).load()
	if data.is_empty(): return null
	var profile := PlayerProfile.new()
	profile.restore(data)
	profile.profile_id = id
	return profile

## 保存当前玩家档案
func save_current_profile() -> Error:
	if needs_initial_name: return ERR_UNCONFIGURED
	if current_profile == null: return ERR_UNCONFIGURED
	return Global.game.storage.open_profile(&"vanilla", current_profile.profile_id).save(current_profile.save())

func _valid_profile_id(profile_id: StringName) -> bool:
	var value := str(profile_id)
	return not value.is_empty() and value != "." and value != ".." and value == value.validate_filename()
