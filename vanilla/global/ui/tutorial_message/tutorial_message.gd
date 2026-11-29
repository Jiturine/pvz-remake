class_name TutorialMessage extends BasePanel
## 关卡操作提示

## 居中显示的提示文字
@export var label: Label

var _text: String
var _persistent: bool
var _duration := 5.0

func setup(data: Dictionary) -> void:
	_text = str(data.get("text", ""))
	_persistent = bool(data.get("persistent", false))
	_duration = float(data.get("duration", 5.0))

func _ready() -> void:
	label.text = _text
	_show_level_one_tutorial()

func _show_level_one_tutorial() -> void:
	var pulse := create_tween().set_loops()
	pulse.tween_property(label, "modulate:a", 192.0 / 255.0, 0.375) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(label, "modulate:a", 1.0, 0.375) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not _persistent:
		get_tree().create_timer(_duration, false).timeout.connect(request_close, CONNECT_ONE_SHOT)
