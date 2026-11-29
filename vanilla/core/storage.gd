class_name Storage extends RefCounted
## 游戏本体提供的 Mod 持久数据服务

const FILE_NAME := "data.bin"
const BACKUP_NAME := "data.backup.bin"
const PENDING_NAME := "data.pending.bin"
const FORMAT_VERSION := 1

var _root: String

func _init(root: String = "user://") -> void:
	_root = root

func open_global(mod_id: StringName) -> DataStore:
	if not _valid_id(str(mod_id)):
		return null
	return DataStore.new(_root.path_join("mods").path_join(str(mod_id)))


func open_profile(mod_id: StringName, profile_id: StringName) -> DataStore:
	if not _valid_id(str(mod_id)) or not _valid_id(str(profile_id)):
		return null
	return DataStore.new(_root.path_join("profiles").path_join(str(profile_id)).path_join("mods").path_join(str(mod_id)))


func open_save(mod_id: StringName, profile_id: StringName, save_id: StringName) -> DataStore:
	if not _valid_id(str(mod_id)) or not _valid_id(str(profile_id)) or not _valid_id(str(save_id)):
		return null
	return DataStore.new(_root.path_join("profiles").path_join(str(profile_id)).path_join("saves").path_join(str(save_id)).path_join("mods").path_join(str(mod_id)))


## 只列出该模组已保存数据的玩家，其他模组的目录不混入列表。
func list_profiles(mod_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if not _valid_id(str(mod_id)): return result
	for id in _directories(_root.path_join("profiles")):
		var store := open_profile(mod_id, StringName(id))
		if store != null and store.exists(): result.append(StringName(id))
	return result

## 整个玩家目录一同归档，保留各模组进度及局内存档。
func archive_profile(profile_id: StringName) -> Error:
	if not _valid_id(str(profile_id)): return ERR_INVALID_PARAMETER
	var archive := _root.path_join("deleted_profiles")
	var error := DirAccess.make_dir_recursive_absolute(archive)
	if error != OK: return error
	var destination := archive.path_join(str(profile_id) + "_" + Crypto.new().generate_random_bytes(6).hex_encode())
	return DirAccess.rename_absolute(_root.path_join("profiles").path_join(str(profile_id)), destination)

func list_saves(mod_id: StringName, profile_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if not _valid_id(str(mod_id)) or not _valid_id(str(profile_id)): return result
	var directory := _root.path_join("profiles").path_join(str(profile_id)).path_join("saves")
	for id in _directories(directory):
		var store := open_save(mod_id, profile_id, StringName(id))
		if store != null and store.exists(): result.append(StringName(id))
	return result

## 删除整个槽位，各模组附属数据随快照一起进入回收站。
func delete_save(profile_id: StringName, save_id: StringName) -> Error:
	if not _valid_id(str(profile_id)) or not _valid_id(str(save_id)): return ERR_INVALID_PARAMETER
	var directory := _root.path_join("profiles").path_join(str(profile_id)).path_join("saves").path_join(str(save_id))
	if not DirAccess.dir_exists_absolute(directory): return OK
	return OS.move_to_trash(ProjectSettings.globalize_path(directory))

func _directories(path: String) -> PackedStringArray:
	return DirAccess.get_directories_at(path) if DirAccess.dir_exists_absolute(path) else PackedStringArray()

func _valid_id(value: String) -> bool:
	if value.is_empty() or value == "." or value == ".." or value != value.validate_filename():
		return false
	for character in value:
		var code := character.unicode_at(0)
		if not ((code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or character == "_" or character == "-" or character == "."):
			return false
	return true


class DataStore extends RefCounted:
	## 可选业务校验；无效的正式数据也会回退备份。
	var validator: Callable
	## 最近一次读写结果；已有文件损坏时不会用默认数据覆盖。
	var last_error: Error = OK
	## Mod 自身的数据版本，迁移和版本回退由调用方决定。
	var data_version := 0
	var _directory: String
	## 正式文件损坏时，提交新数据也必须保留有效备份。
	var _using_backup := false

	func exists() -> bool:
		return FileAccess.file_exists(_directory.path_join(FILE_NAME)) or FileAccess.file_exists(_directory.path_join(BACKUP_NAME))

	func _init(directory: String) -> void:
		_directory = directory

	## 数据由调用方持有，本类不缓存；无文件时返回默认值。
	func load(default_data: Dictionary = {}) -> Dictionary:
		var record := _load_record()
		return record.get("data", default_data).duplicate(true) if last_error == OK else {}

	## 可直接保存，不要求先 load；写入前检查已有文件是否损坏。
	func save(data: Dictionary, version: int = 1) -> Error:
		_load_record()
		if last_error != OK:
			return last_error
		last_error = _write_pending(data, version)
		if last_error == OK:
			last_error = _commit_pending()
		if last_error == OK:
			_using_backup = false
			data_version = version
		return last_error

	# 优先读取正式文件，再回退备份；区分无数据和已有文件损坏。
	func _load_record() -> Dictionary:
		var current := _directory.path_join(FILE_NAME)
		var backup := _directory.path_join(BACKUP_NAME)
		var record := _read(current)
		_using_backup = false
		if record.is_empty():
			record = _read(backup)
			_using_backup = not record.is_empty()
		data_version = int(record.get("version", 0))
		last_error = ERR_INVALID_DATA if record.is_empty() and (FileAccess.file_exists(current) or FileAccess.file_exists(backup)) else OK
		return record

	# 临时文件完整写入并关闭后才开始轮换，写入失败不改动旧数据。
	func _write_pending(data: Dictionary, version: int) -> Error:
		if version < 1:
			return ERR_INVALID_DATA
		var error := DirAccess.make_dir_recursive_absolute(_directory)
		if error != OK:
			return error
		var file := FileAccess.open(_directory.path_join(PENDING_NAME), FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		file.store_var({"format_version": FORMAT_VERSION, "version": version, "data": data}, false)
		file.flush()
		error = file.get_error()
		file.close()
		return error

	# 保留上一版有效数据，再将临时文件改名为正式文件。
	func _commit_pending() -> Error:
		var current := _directory.path_join(FILE_NAME)
		var backup := _directory.path_join(BACKUP_NAME)
		var error: Error = OK
		if FileAccess.file_exists(current):
			if _using_backup:
				# 当前文件损坏，只删除它，不覆盖刚刚读出的有效备份。
				error = DirAccess.remove_absolute(current)
			else:
				# 当前文件有效，替换上一版备份。
				if FileAccess.file_exists(backup):
					error = DirAccess.remove_absolute(backup)
					if error != OK:
						return error
				error = DirAccess.rename_absolute(current, backup)
			if error != OK:
				return error
		error = DirAccess.rename_absolute(_directory.path_join(PENDING_NAME), current)
		if error != OK and FileAccess.file_exists(backup):
			# 提交失败时尝试回填正式文件，备份仍保留，返回原始提交错误。
			DirAccess.copy_absolute(backup, current)
		return error

	# 只校验存储外壳，允许 Godot 值类型；读取时不实例化对象。
	func _read(path: String) -> Dictionary:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return {}
		var value: Variant = file.get_var(false)
		var error := file.get_error()
		file.close()
		if error != OK or not value is Dictionary:
			return {}
		if value.get("format_version", -1) != FORMAT_VERSION or int(value.get("version", 0)) < 1 or not value.get("data") is Dictionary:
			return {}
		if validator.is_valid() and not validator.call(value["data"]):
			return {}
		return value
