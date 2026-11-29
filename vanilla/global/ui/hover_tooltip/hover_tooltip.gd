class_name HoverTooltip extends PanelContainer
## 仅负责文字、显隐和闪烁；悬停与摆放由使用方管理。

@export var label: RichTextLabel
var _flash_tween: Tween
@export_multiline var text: String = ""

func _ready() -> void:
	set_text(text)

func set_text(value: String) -> void:
	text = value
	label.text = value
	label.visible = not value.is_empty()
	# 等文字最小尺寸更新后收缩面板，通过布局预设维持底部居中。
	_fit_text.call_deferred()
	if value.is_empty():
		hide()

func show_tooltip() -> void:
	visible = not text.is_empty()

func hide_tooltip() -> void:
	stop_flash()
	hide()

## 闪烁提示文字，重复调用时重新开始。
func flash(times: int = 3) -> void:
	stop_flash()
	_flash_tween = create_tween().set_loops(maxi(times, 1))
	_flash_tween.tween_property(label, "modulate:a", 0.25, 0.1)
	_flash_tween.tween_property(label, "modulate:a", 1.0, 0.1)

## 停止闪烁并恢复文字。
func stop_flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
		_flash_tween = null
	label.modulate.a = 1.0

## 文字变短时重新应用最小尺寸布局，避免保留旧宽度和偏移。
func _fit_text() -> void:
	set_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	# 保留水平居中，让提示从宿主底边向下展开。
	var fitted_height := get_combined_minimum_size().y
	offset_top = 0.0
	offset_bottom = fitted_height
