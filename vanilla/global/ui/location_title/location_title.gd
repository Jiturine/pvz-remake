class_name LocationTitle extends BasePanel
## 显示关卡开场时的地点名称

## 地点名称文本
@export var label: Label

var _text: String

## 接收打开面板时传入的地点名称
func setup(data: Dictionary) -> void:
	_text = str(data.get("text", ""))

func _ready() -> void:
	label.text = _text
	var tween := create_tween()
	tween.tween_interval(2.33)
	tween.tween_property(label, "modulate:a", 0.0, 0.17)
	tween.tween_callback(request_close)
