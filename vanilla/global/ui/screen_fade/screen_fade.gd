class_name ScreenFade extends BasePanel
## 在不同场景或面板之间提供全屏纯色遮罩。

## 遮罩达到完全不透明时发出。
signal covered

## 全屏遮罩节点。
@export var overlay: ColorRect

var _color := Color.WHITE
var _duration := 2.0


## 接收遮罩颜色和渐入时长。
func setup(data: Dictionary) -> void:
	_color = data.get("color", Color.WHITE)
	_duration = maxf(float(data.get("duration", 2.0)), 0.0)


func _ready() -> void:
	overlay.color = Color(_color, 0.0)
	if is_zero_approx(_duration):
		overlay.color = _color
		covered.emit()
		return
	var tween := create_tween()
	tween.tween_property(overlay, "color", _color, _duration)
	tween.tween_callback(covered.emit)
