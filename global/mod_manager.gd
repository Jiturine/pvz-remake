class_name ModManager
## 分别发现和启用模组；开发环境读取目录，发布版挂载 PCK/ZIP。

signal mod_activated(mod_id: StringName)
signal mod_failed(mod_id: StringName, reason: String)
signal all_mods_activated
signal mod_deactivated(mod_id: StringName)

const MANIFEST_FILENAME := "mod_manifest.yaml"

## 已发现的模组清单与来源。
var discovered_manifests: Dictionary[StringName, ModManifest]

## 当前启用的模组。
var active_mods: Dictionary[StringName, Mod]
var failed_mods: Dictionary[StringName, String]

## 挂载及覆盖持续到进程退出。
var mounted_packs: Dictionary[StringName, String]
var override_packs: Dictionary[StringName, String]


func get_external_mod_dir() -> String:
	return OS.get_executable_path().get_base_dir().path_join("mods")


func discover_all_mods() -> void:
	var manifest := ModManifest.new()
	manifest.kind = ModManifest.Kind.Builtin
	manifest.install_path = "res://vanilla"
	manifest.resource_root = "res://vanilla"
	discover_source(manifest)
	if OS.has_feature("editor"):
		_scan_development_directories("res://mods")
	else:
		_scan_resource_packs(get_external_mod_dir())

## 启用所有模组
func activate_all_mods() -> void:
	for mod_id: StringName in discovered_manifests:
		await activate_mod(mod_id)
	all_mods_activated.emit()

## 启用某个模组
func activate_mod(mod_id: StringName) -> Mod:
	if active_mods.has(mod_id):
		return active_mods[mod_id]
	if Global.game != null and Global.game.battle != null:
		push_warning("请先退出草坪战斗，再启用 Mod '%s'。" % mod_id)
		return null
	var manifest: ModManifest = discovered_manifests[mod_id]
	var script: Script = load(manifest.resolve_resource(manifest.entry))
	var mod: Mod = script.new()
	mod.manifest = manifest
	await mod.activate()

	active_mods[manifest.mod_id] = mod
	mod_activated.emit(manifest.mod_id)
	return mod


## 停用入口及注册内容，不卸载资源包。
func deactivate_mod(mod_id: StringName) -> void:
	var mod: Mod = active_mods.get(mod_id)
	if mod == null:
		return
	if Global.game.battle != null:
		push_warning("请先退出草坪战斗，再停用 Mod '%s'。" % mod_id)
		return
	mod.deactivate()
	Global.game.almanac_manager.unregister_provider(mod_id)
	Global.settings.unregister_provider(mod_id)
	Global.game.store_manager.unregister_provider(mod_id)
	Global.game.card_manager.unregister_provider(mod_id)
	Global.game.rule_registry.unregister_provider(mod_id)
	Global.entity_registry.unregister_provider(mod_id)
	Global.component_registry.unregister_provider(mod_id)
	active_mods.erase(mod_id)
	mod_deactivated.emit(mod_id)


func deactivate_all_mods() -> void:
	for mod_id: StringName in active_mods.keys():
		deactivate_mod(mod_id)


func resolve_resource(mod_id: StringName, relative_path: String) -> String:
	return discovered_manifests[mod_id].resolve_resource(relative_path)


## 读取清单；目录中没有清单时不作为模组。
func discover_source(manifest: ModManifest) -> bool:
	var path := manifest.resolve_resource(MANIFEST_FILENAME)
	if not FileAccess.file_exists(path):
		return false
	var data: Dictionary = TextSerializer.load_file(path)
	manifest.mod_id = StringName(data["mod_id"])
	manifest.name = data["name"]
	manifest.version = data["version"]
	manifest.description = data["description"]
	manifest.entry = data["entry"]
	manifest.replace_files = data.get("replace_files", false)
	discovered_manifests[manifest.mod_id] = manifest
	return true


func _scan_development_directories(base_path: String) -> void:
	if not DirAccess.dir_exists_absolute(base_path):
		return
	var directories := DirAccess.get_directories_at(base_path)
	directories.sort()
	for directory: String in directories:
		if not directory.begins_with("."):
			var manifest := ModManifest.new()
			manifest.kind = ModManifest.Kind.DevelopmentDir
			manifest.install_path = base_path.path_join(directory)
			manifest.resource_root = manifest.install_path
			discover_source(manifest)

## 扫描并发现模组资源包
func _scan_resource_packs(base_path: String) -> void:
	if not DirAccess.dir_exists_absolute(base_path):
		return
	var files := DirAccess.get_files_at(base_path)
	files.sort()
	var pack_ids: Array[StringName] = []
	for file_name: String in files:
		if file_name.get_extension().to_lower() not in ["pck", "zip"]:
			continue
		var mod_id := StringName(file_name.get_basename())
		var path := base_path.path_join(file_name)
		if not ProjectSettings.load_resource_pack(path, false):
			_record_failure(mod_id, "挂载资源包失败：%s" % path)
			continue
		mounted_packs[mod_id] = path
		var manifest := ModManifest.new()
		manifest.kind = ModManifest.Kind.ResourcePack
		manifest.install_path = path
		manifest.resource_root = "res://mods/%s" % mod_id
		if discover_source(manifest):
			pack_ids.append(mod_id)

	# 清单全部读取后再启用覆盖，避免其他包覆盖尚未读取的清单。
	for mod_id: StringName in pack_ids:
		if not discovered_manifests[mod_id].replace_files:
			continue
		var path: String = mounted_packs[mod_id]
		if ProjectSettings.load_resource_pack(path, true):
			override_packs[mod_id] = path
		else:
			discovered_manifests.erase(mod_id)
			_record_failure(mod_id, "启用资源包覆盖失败：%s" % path)


func _record_failure(mod_id: StringName, reason: String) -> void:
	failed_mods[mod_id] = reason
	mod_failed.emit(mod_id, reason)
