class_name AlmanacZombieEntry extends AlmanacEntry
## 僵尸分类条目

## 僵尸特性
@export_multiline var traits: String

## 僵尸故事
@export_multiline var story: String

## 分类目录中的缩略按钮场景
@export var window_scene: PackedScene = preload("res://vanilla/global/ui/almanac/zombie_window/zombie_window.tscn")

func overview_text() -> String:
	return "\n\n".join([summary, traits, story].filter(func(text: String): return not text.is_empty()))
