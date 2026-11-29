class_name AlmanacSection extends Resource
## 图鉴条目的一个章节

class Content extends RefCounted:
	var text: String
	var scene: PackedScene

	static func paragraph(value: String) -> Content:
		var item := Content.new()
		item.text = value
		return item

	static func embedded(value: PackedScene) -> Content:
		var item := Content.new()
		item.scene = value
		return item
		
## 章节的唯一标识符
@export var section_id: StringName

## 章节标题
@export var title: String

## 内容来源的标识符
@export var source_provider: StringName

## 章节正文内容
var content: Array[Content] = []

## 子章节
var sections: Array[AlmanacSection] = []

## 将子章节展开平铺，供校验、搜索和页面共用
static func flatten(roots: Array[AlmanacSection]) -> Array[AlmanacSection]:
	var result: Array[AlmanacSection] = []
	var pending := roots.duplicate()
	var visited := {}
	while not pending.is_empty():
		var section: AlmanacSection = pending.pop_front()
		result.append(section)
		if section == null or visited.has(section):
			continue
		visited[section] = true
		for index in range(section.sections.size() - 1, -1, -1):
			pending.push_front(section.sections[index])
	return result

func validate() -> String:
	if section_id.is_empty() or title.is_empty():
		return "section_id 和 title 不能为空"
	for item in content:
		if item == null:
			return "content 不能包含空对象"
		if item.scene != null:
			var state := item.scene.get_state()
			while state != null and state.get_node_count() > 0 and state.get_node_type(0).is_empty():
				state = state.get_base_scene_state()
			if state == null or state.get_node_count() == 0 or not ClassDB.is_parent_class(state.get_node_type(0), &"Control"):
				return "章节场景的根节点必须继承 Control"
	return ""

## 提取用于搜索的文字内容的辅助方法
## 去掉 BBCode 形式的 方括号修饰
static func to_search_text(source: String) -> String:
	var tags := RegEx.new()
	tags.compile("\\[[^\\]]*\\]")
	return tags.sub(source, "", true).replace("\n", " ")

## 提取用于搜索的文字内容
func searchable_text() -> String:
	var paragraphs := PackedStringArray()
	for item in content:
		if item.scene == null:
			paragraphs.append(to_search_text(item.text))
	return " ".join(paragraphs)
