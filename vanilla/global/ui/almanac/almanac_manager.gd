class_name AlmanacManager extends RefCounted
## 图鉴条目的注册、查询、追加章节与搜索。

## 图鉴条目更新时触发
signal changed

## 条目的追加章节
class Addition:
	var entry_id: StringName
	var provider_id: StringName
	var sections: Array[AlmanacSection] = []

## 搜索结果
class SearchResult:
	var entry: AlmanacEntry
	var section_id: StringName
	var score := 0

## 所有的图鉴条目
var entries: Dictionary[StringName, AlmanacEntry] = {}

## 所有的图鉴条目追加章节
var additions: Array[Addition] = []

## 注册条目
func register_entry(entry: AlmanacEntry) -> void:
	if entry == null:
		push_error("图鉴：条目不能为空。")
		return
	var provider_id := entry.provider_id
	if provider_id.is_empty():
		push_error("图鉴：提供者为空。")
		return
	var error := entry.validate()
	if not error.is_empty():
		push_error("图鉴：%s" % error)
		return
	if entries.has(entry.entry_id):
		push_error("图鉴：条目 '%s' 已注册。" % entry.entry_id)
		return
	for id in [entry.entity_id, entry.background_entity_id]:
		if not id.is_empty() and Global.entity_registry.get_definition(id) == null:
			push_error("图鉴：预览实体 '%s' 未注册。" % id)
			return
	if not _validate_sections(entry.sections, entry.entry_id):
		return
	for section in AlmanacSection.flatten(entry.sections):
		section.source_provider = provider_id
	entries[entry.entry_id] = entry
	changed.emit()

## 向条目文章追加章节
func append_sections(entry_id: StringName, sections: Array[AlmanacSection], provider_id: StringName) -> void:
	if entry_id.is_empty() or sections.is_empty() or provider_id.is_empty():
		push_error("图鉴：追加章节时必须提供条目 ID、章节和提供者。")
		return
	if not _validate_sections(sections, entry_id):
		return
	var addition := Addition.new()
	addition.entry_id = entry_id
	addition.provider_id = provider_id
	addition.sections = sections.duplicate()
	for section in AlmanacSection.flatten(sections):
		section.source_provider = provider_id
	additions.append(addition)
	changed.emit()

## 移除某个内容来源的所有条目
func unregister_provider(provider_id: StringName) -> void:
	var removed := false
	for entry_id: StringName in entries.keys():
		if entries[entry_id].provider_id == provider_id:
			entries.erase(entry_id)
			removed = true
	var old_size := additions.size()
	additions = additions.filter(func(item: Addition): return item.provider_id != provider_id)
	removed = removed or old_size != additions.size()
	if removed:
		changed.emit()

func _validate_sections(sections: Array[AlmanacSection], entry_id: StringName) -> bool:
	var used := {}
	var entry: AlmanacEntry = entries.get(entry_id)
	if entry != null:
		for section in AlmanacSection.flatten(entry.sections):
			used[section.section_id] = true
	for record in additions:
		if record.entry_id == entry_id:
			for section in AlmanacSection.flatten(record.sections):
				used[section.section_id] = true
	for section in AlmanacSection.flatten(sections):
		if section == null or not section.validate().is_empty():
			push_error("图鉴：文章 '%s' 包含无效章节。" % entry_id)
			return false
		if used.has(section.section_id):
			push_error("图鉴：文章 '%s' 中章节 '%s' 重复。" % [entry_id, section.section_id])
			return false
		used[section.section_id] = true
	return true

## 获取集成了追加章节的完整条目文章内容
func get_resolved_sections(entry_id: StringName) -> Array[AlmanacSection]:
	var entry := get_entry(entry_id)
	if entry == null:
		return []
	var roots := entry.sections.duplicate()
	for addition in additions:
		if addition.entry_id == entry_id:
			roots.append_array(addition.sections)
	return roots

## 默认只查询已开放条目；内容管理可显式包含未开放内容。
func get_entry(entry_id: StringName, include_locked := false) -> AlmanacEntry:
	var entry: AlmanacEntry = entries.get(entry_id)
	return entry if entry != null and (include_locked or entry.is_unlocked()) else null


## 返回按 order、ID 排序的条目，默认只包含已开放内容。
func get_entries(include_locked := false) -> Array[AlmanacEntry]:
	var result: Array[AlmanacEntry] = []
	for entry in entries.values():
		if include_locked or entry.is_unlocked():
			result.append(entry)
	result.sort_custom(func(a: AlmanacEntry, b: AlmanacEntry) -> bool:
		if a.order != b.order:
			return a.order < b.order
		return str(a.entry_id) < str(b.entry_id))
	return result


#region 全文搜索

## 遍历条目进行子串搜索；空格分隔的多个关键词必须全部命中
func search(query: String) -> Array[SearchResult]:
	var tokens := query.strip_edges().to_lower().split(" ", false)
	var results: Array[SearchResult] = []
	for entry in get_entries():
		var result := _score_entry(entry, tokens)
		if result != null:
			results.append(result)
	results.sort_custom(func(a: SearchResult, b: SearchResult) -> bool:
		if a.score != b.score:
			return a.score > b.score
		if a.entry.order != b.entry.order:
			return a.entry.order < b.entry.order
		return str(a.entry.entry_id) < str(b.entry.entry_id)
	)
	return results


func _score_entry(entry: AlmanacEntry, tokens: PackedStringArray) -> SearchResult:
	var result := SearchResult.new()
	result.entry = entry
	if tokens.is_empty():
		return result

	var name_and_aliases := "%s %s" % [entry.display_name, " ".join(entry.aliases)]
	var ids_and_tags := "%s %s %s" % [entry.entry_id, entry.entity_id, " ".join(entry.tags)]
	var summary := AlmanacSection.to_search_text(entry.summary)
	var sections: Array[Dictionary] = []
	for section in AlmanacSection.flatten(get_resolved_sections(entry.entry_id)):
		sections.append({"id": section.section_id, "title": section.title, "body": section.searchable_text()})

	name_and_aliases = name_and_aliases.to_lower()
	ids_and_tags = ids_and_tags.to_lower()
	summary = summary.to_lower()
	var best_section_score := 0
	for token in tokens:
		var token_score := 0
		if name_and_aliases.contains(token):
			token_score = 100
		elif ids_and_tags.contains(token):
			token_score = 70
		elif summary.contains(token):
			token_score = 30
		for section: Dictionary in sections:
			var section_score := 50 if str(section.title).to_lower().contains(token) else (20 if str(section.body).to_lower().contains(token) else 0)
			if section_score > token_score:
				token_score = section_score
			if section_score >= token_score and section_score > best_section_score:
				best_section_score = section_score
				result.section_id = section.id
		if token_score == 0:
			return null
		result.score += token_score
	return result

#endregion
