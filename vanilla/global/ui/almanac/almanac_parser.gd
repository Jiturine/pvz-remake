class_name AlmanacParser extends RefCounted
## 将默认图鉴格式的字典转换为条目和追加章节

class Addition:
	var provider_id: StringName
	var entry_id: StringName
	var sections: Array[AlmanacSection] = []

class ParseResult:
	var entries: Array[AlmanacEntry] = []
	var additions: Array[Addition] = []
	var errors: Array[String] = []

static func parse(data: Dictionary) -> ParseResult:
	var provider_id := StringName(data["provider_id"])
	var result := ParseResult.new()
	var entries: Array = data.get("entries", [])
	for index in entries.size():
		var raw: Dictionary = entries[index]
		var location := "entries[%d]" % index
		if not raw.has("display_name"):
			_parse_addition(raw, provider_id, result, location)
		else:
			var entry := _parse_entry(raw, provider_id, result, location)
			if entry != null:
				result.entries.append(entry)
	return result


static func _parse_entry(value: Dictionary, provider_id: StringName, report: ParseResult, location: String) -> AlmanacEntry:
	var entry: AlmanacEntry
	match StringName(str(value.get("entry_type", "article"))):
		&"plant": entry = AlmanacPlantEntry.new()
		&"zombie": entry = AlmanacZombieEntry.new()
		&"article": entry = AlmanacEntry.new()
		_:
			report.errors.append("%s：未知条目类型" % location)
			return null
	entry.entry_id = StringName(value.get("entry_id", ""))
	entry.provider_id = provider_id
	entry.display_name = str(value.get("display_name", ""))
	entry.summary = str(value.get("summary", ""))
	if entry is AlmanacPlantEntry:
		entry.card_id = StringName(str(value.get("card_id", "")))
	if entry is AlmanacZombieEntry and value.has("window_scene"):
		entry.window_scene = _load_provider_scene(value.window_scene, provider_id, report, location + ".window_scene")
		if entry.window_scene == null:
			return null
	if entry is AlmanacPlantEntry or entry is AlmanacZombieEntry:
		entry.traits = str(value.get("traits", ""))
		entry.story = str(value.get("story", ""))
	entry.entity_id = StringName(str(value.get("entity_id", "")))
	entry.background_entity_id = StringName(str(value.get("background_entity_id", "")))
	for key in ["preview", "preview_background"]:
		if value.has(key):
			var resource := _load_resource(value[key], provider_id, report, location + "." + key)
			if resource == null:
				return null
			entry.set(key, resource)
	for key in ["preview_offset", "preview_scale", "background_offset", "background_scale"]:
		if not value.has(key):
			continue
		var pair: Variant = value[key]
		entry.set(key, Vector2(pair[0], pair[1]))
	entry.aliases = _string_array(value.get("aliases", []))
	entry.tags = _string_array(value.get("tags", []))
	entry.order = int(value.get("order", 0))
	entry.sections = _parse_sections(value.get("sections", []), report, location, provider_id)
	return entry


## 追加与新文章共用 sections 写法，ID 原样保留。
static func _parse_addition(raw: Dictionary, provider_id: StringName, report: ParseResult, location: String) -> void:
	var target := StringName(raw.get("entry_id", ""))
	var sections := _parse_sections(raw.get("sections", []), report, location, provider_id)
	var addition := Addition.new()
	addition.provider_id = provider_id
	addition.entry_id = target
	addition.sections = sections
	report.additions.append(addition)


## 错误隔离到单个章节。同一文件其他合法文章仍会被注册。
static func _parse_sections(value: Array, report: ParseResult, location: String, provider_id: StringName) -> Array[AlmanacSection]:
	var result: Array[AlmanacSection] = []
	for index in value.size():
		var raw: Dictionary = value[index]
		var section := AlmanacSection.new()
		section.section_id = StringName(raw.get("section_id", ""))
		section.title = str(raw.get("title", ""))
		var error_count := report.errors.size()
		section.content = _parse_content(raw.get("content", []), provider_id, report, str(section.section_id))
		if section.content.is_empty() and report.errors.size() > error_count:
			continue
		section.sections = _parse_sections(raw.get("sections", []), report, str(section.section_id), provider_id)
		var error := section.validate()
		if not error.is_empty():
			report.errors.append("%s: %s" % [location, error])
		else:
			result.append(section)
	return result


## content 的每一项是文字，或一个场景引用。长文字文件读取后也归为文字。
## 坏项只影响自身；同一章节中其他段落仍可显示。
static func _parse_content(value: Variant, provider_id: StringName, report: ParseResult, location: String) -> Array[AlmanacSection.Content]:
	var result: Array[AlmanacSection.Content] = []
	if not value is Array:
		report.errors.append("%s.content 必须是数组" % location)
		return result
	for index in value.size():
		var raw: Variant = value[index]
		var at := "%s.content[%d]" % [location, index]
		if raw is String:
			result.append(AlmanacSection.Content.paragraph(raw))
		elif raw is Dictionary and raw.size() == 1 and raw.has("scene") and raw.scene is String:
			var scene := _load_provider_scene(raw.scene, provider_id, report, at)
			if scene != null:
				result.append(AlmanacSection.Content.embedded(scene))
		elif raw is Dictionary and raw.size() == 1 and raw.has("text_file") and raw.text_file is String:
			var path := _resolve_provider_path(raw.text_file, provider_id, report, at)
			if path.is_empty():
				continue
			var file := FileAccess.open(path, FileAccess.READ)
			if file == null:
				report.errors.append("%s：无法读取正文文件 %s" % [at, raw.text_file])
			else:
				result.append(AlmanacSection.Content.paragraph(file.get_as_text()))
		else:
			report.errors.append("%s：必须是字符串、场景引用或 text_file 引用" % at)
	return result


static func _load_resource(path: String, provider_id: StringName, report: ParseResult, location: String) -> Resource:
	var resolved := _resolve_provider_path(path, provider_id, report, location)
	if resolved.is_empty():
		return null
	var resource := ResourceLoader.load(resolved)
	if resource == null:
		report.errors.append("%s：无法加载资源 %s" % [location, path])
	return resource


# 相对路径属于当前提供者；唯一允许的绝对前缀是 res://vanilla/，不能越界或访问其他 Mod。
static func _resolve_provider_path(relative_path: String, provider_id: StringName, report: ParseResult, location: String) -> String:
	var resolved := ""
	var builtin := ModManifest.new()
	builtin.resource_root = "res://vanilla"
	if relative_path.begins_with("res://vanilla/"):
		resolved = builtin.resolve_resource(relative_path.trim_prefix("res://vanilla/"))
	elif provider_id == &"vanilla":
		resolved = builtin.resolve_resource(relative_path)
	elif Global.mod_manager != null:
		resolved = Global.mod_manager.resolve_resource(provider_id, relative_path)
	if resolved.is_empty():
		report.errors.append("%s：提供者 '%s' 的资源路径无效：%s" % [location, provider_id, relative_path])
	return resolved


static func _load_provider_scene(relative_path: String, provider_id: StringName, report: ParseResult, location: String) -> PackedScene:
	var scene := _load_resource(relative_path, provider_id, report, location) as PackedScene
	if scene == null:
		report.errors.append("%s 必须引用 PackedScene 场景资源" % location)
	return scene


static func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item in value:
			result.append(str(item))
	return result
