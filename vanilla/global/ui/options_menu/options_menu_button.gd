extends AnimatedButton
## 选项面板按钮：文字由场景中的 Label 绘制，支持阴影。

@export var text_label: Label

var _normal_color: Color

func _ready() -> void:
	super._ready()
	_normal_color = text_label.get_theme_color("font_color")
	draw.connect(_update_text_color)
	_update_text_color()

func _update_text_color() -> void:
	var color := _normal_color
	if disabled:
		color = Color(0.25, 0.4, 0.25)
	elif is_hovered():
		color = Color8(1, 233, 1)
	text_label.add_theme_color_override("font_color", color)
