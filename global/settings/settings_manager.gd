class_name SettingsManager extends RefCounted
## 管理游戏设置的管理类

## 注册表有新注册条目时发出。
signal setting_registered(id: StringName)

## 注册表删除条目时发出。
signal setting_unregistered(id: StringName)

## 值已经完成 normalize 并执行定义的 apply 回调后发出。
signal setting_changed(id: StringName, value: Variant)

## ConfigFile 的用户目录路径
const SETTINGS_PATH := "user://settings.cfg"

## 已注册设置
var settings: Dictionary[StringName, BaseSetting]

## Mod 注册的自定义设置页面
var custom_pages: Dictionary[StringName, PackedScene]

## 尚未注册或已注销设置的存档偏好
var _saved_values: Dictionary[StringName, Variant]

func initialize() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	if config.has_section("settings"):
		# 此时 Mod 尚未注册，先保留原始值，注册时再由对应 setting.normalize 校验。
		for key: StringName in config.get_section_keys("settings"):
			_saved_values[key] = config.get_value("settings", key)

#region 设置注册

func register_setting(setting: BaseSetting) -> void:
	var previous: BaseSetting = settings.get(setting.id)
	var restored: Variant = previous.value if previous != null else _saved_values.get(
		setting.id, setting.get_default_value()
	)
	setting.value = setting.normalize(restored)
	settings[setting.id] = setting
	_saved_values.erase(setting.id)
	setting.apply(setting.value)
	setting_registered.emit(setting.id)

## 注销单个设置定义及其运行时绑定，但保留值，使相同 ID 再次注册时能够恢复偏好。
func unregister_setting(id: StringName) -> void:
	if not settings.has(id):
		return
	# 注销前保存当前偏好，供再次注册恢复。
	_saved_values[id] = settings[id].value
	settings[id].unregister()
	settings.erase(id)
	setting_unregistered.emit(id)


## 注销 provider 的所有设置；由 ModManager 在停用 Mod 时作为注册表清理兜底调用。
func unregister_provider(provider_id: StringName) -> void:
	var provider_setting_ids: Array[StringName]
	for id: StringName in settings:
		if settings[id].provider == provider_id:
			provider_setting_ids.append(id)
	for id: StringName in provider_setting_ids:
		unregister_setting(id)
	custom_pages.erase(provider_id)


func get_value(id: StringName) -> Variant:
	assert(settings.has(id), "设置 '%s' 未注册。" % id)
	return settings[id].value


func set_value(id: StringName, value: Variant) -> void:
	var setting := settings[id]
	var normalized: Variant = setting.normalize(value)
	if setting.value == normalized:
		return
	setting.value = normalized
	setting.apply(normalized)
	setting_changed.emit(id, normalized)


func reset_value(id: StringName) -> void:
	set_value(id, settings[id].get_default_value())


func get_settings(category: int = -1) -> Array[BaseSetting]:
	var result: Array[BaseSetting]
	for setting: BaseSetting in settings.values():
		if category < 0 or setting.category == category:
			result.append(setting)
	result.sort_custom(func(a: BaseSetting, b: BaseSetting): return a.order < b.order)
	return result


func get_provider_settings(provider_id: StringName) -> Array[BaseSetting]:
	var result: Array[BaseSetting]
	for setting: BaseSetting in settings.values():
		if setting.provider == provider_id:
			result.append(setting)
	result.sort_custom(func(a: BaseSetting, b: BaseSetting): return a.order < b.order)
	return result


func get_providers() -> Array[StringName]:
	var result: Array[StringName]
	for setting: BaseSetting in settings.values():
		if not result.has(setting.provider):
			result.append(setting.provider)
	for provider_id: StringName in custom_pages:
		if not result.has(provider_id):
			result.append(provider_id)
	result.sort()
	return result


func register_custom_page(provider_id: StringName, page: PackedScene) -> void:
	assert(not provider_id.is_empty(), "自定义设置页必须指定提供者 ID。")
	custom_pages[provider_id] = page

#endregion

func save() -> void:
	# 合并未注册设置的偏好和已注册实例的当前值。
	var config := ConfigFile.new()
	for id: StringName in _saved_values:
		config.set_value("settings", id, _saved_values[id])
	for setting: BaseSetting in settings.values():
		config.set_value("settings", setting.id, setting.value)
	var error := config.save(SETTINGS_PATH)
	assert(error == OK, "保存设置失败：%s" % error_string(error))
