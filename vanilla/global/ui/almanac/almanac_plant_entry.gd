class_name AlmanacPlantEntry extends AlmanacEntry
## 植物分类条目

## 植物对应的分类页卡片id
@export var card_id: StringName

## 植物特性
@export_multiline var traits: String

## 植物故事
@export_multiline var story: String

func validate() -> String:
	var error := super.validate()
	if not error.is_empty():
		return error
	if card_id.is_empty():
		return "植物条目必须填写 card_id"
	return ""

func overview_text() -> String:
	return "\n\n".join([summary, traits, story].filter(func(text: String): return not text.is_empty()))
