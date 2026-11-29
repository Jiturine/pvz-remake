class_name CreditsText extends Node2D
## 歌词使用可缩放TTF绘制；reanim锚点保持横向中心和文字顶端。
const FONT := preload("res://vanilla/fonts/briannes_hand.ttf")
const FONT_SIZE := 42
const LINE_HEIGHT := 57.0
const OUTLINE_SIZE := 2
var _text := ""
var _black := false

## reanim每帧采样，同一段文字及配色无需重复更新绘制缓存。
func configure(text: String, black: bool) -> void:
	if _text == text and _black == black: return
	_text = text
	_black = black
	queue_redraw()

func _draw() -> void:
	var baseline := FONT.get_ascent(FONT_SIZE)
	var lines := _text.split("\n")
	# 原版先绘制全部描边，再绘制全部主体；黑字不加描边。
	if not _black:
		for index in lines.size():
			var width := FONT.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			FONT.draw_string_outline(get_canvas_item(), Vector2(-width / 2.0, baseline + index * LINE_HEIGHT), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, OUTLINE_SIZE, Color.BLACK)
	for index in lines.size():
		var width := FONT.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		draw_string(FONT, Vector2(-width / 2.0, baseline + index * LINE_HEIGHT), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK if _black else Color.WHITE)
