class_name CrazyDaveSpeechBubble extends Control
## 疯狂戴夫的对话气泡，只负责显示指定文本。

## 气泡中的正文标签
@export var message_label: Label

## 气泡背景
@export var background: TextureRect

## 显示新的对话文本
func show_message(message: String) -> void:
	message_label.text = message
	show()

## 清空文本并隐藏气泡
func clear_message() -> void:
	message_label.text = ""
	hide()
