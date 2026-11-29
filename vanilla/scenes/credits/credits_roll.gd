class_name CreditsRoll extends Control
## 按参考源码 DrawCreditsContent 绘制年度版名单，坐标均为原版字体基线。
var _credits_text: Dictionary = TextSerializer.load_file("res://vanilla/scenes/credits/credits_text.yaml")
const TITLE_FONT := preload("res://vanilla/fonts/houseofterror.otf")
const CREDITS_FONT := TITLE_FONT
## OTF使用像素字号；按原位图标题及岗位文字宽度校准，不能直接沿用原版点数。
const TITLE_FONT_SIZE := 37
const CREDITS_FONT_SIZE := 21
## 保留原版排版行距，字形使用可缩放OTF，不依赖位图字号。
const LINE_HEIGHT := 21.0
const TITLE_LINE_HEIGHT := 54.0
var _lines: Array[Dictionary] = []

func rebuild() -> void:
	_lines.clear()
	var y := 0.0
	_append_line(_credits_text.GAME_NAME, 400.0, y, HORIZONTAL_ALIGNMENT_CENTER, true)
	y += TITLE_LINE_HEIGHT + 20.0
	for section: Dictionary in _credits_text.SECTIONS:
		if section.has("header"):
			if not String(section.header).is_empty():
				_append_line(section.header, 400.0, y, HORIZONTAL_ALIGNMENT_CENTER)
			y += LINE_HEIGHT + 10.0
			continue
		for index in maxi(section.roles.size(), section.names.size()):
			if index < section.roles.size():
				_append_line(section.roles[index], 385.0, y, HORIZONTAL_ALIGNMENT_RIGHT)
			if index < section.names.size():
				_append_line(section.names[index], 415.0, y, HORIZONTAL_ALIGNMENT_LEFT)
			y += LINE_HEIGHT
		y += 10.0
	size = Vector2(800.0, y)
	queue_redraw()

func _append_line(text: String, x: float, y: float, alignment: HorizontalAlignment, title := false) -> void:
	if text.is_empty(): return
	var font: Font = TITLE_FONT if title else CREDITS_FONT
	var font_size := TITLE_FONT_SIZE if title else CREDITS_FONT_SIZE
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if alignment == HORIZONTAL_ALIGNMENT_CENTER: x -= width / 2.0
	elif alignment == HORIZONTAL_ALIGNMENT_RIGHT: x -= width
	_lines.append({"text": text, "position": Vector2(x, y), "font": font, "font_size": font_size})

func _draw() -> void:
	for line in _lines:
		if line.position.y + position.y < -TITLE_LINE_HEIGHT or line.position.y + position.y > 600.0 + TITLE_LINE_HEIGHT:
			continue
		draw_string(line.font, line.position, line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size, Color.WHITE)
