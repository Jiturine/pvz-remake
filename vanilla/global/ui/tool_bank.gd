@abstract class_name ToolBank extends BasePanel
## 工具架公共悬停提示。

@export var button: Button
@export var background: Control
@export var hover_tooltip: HoverTooltip
var _tooltip_override: String
var _has_tooltip_override := false
var _tooltip_allowed := true

func _ready() -> void:
	button.mouse_entered.connect(_on_tooltip_mouse_entered)
	button.mouse_exited.connect(_on_tooltip_mouse_exited)
	button.button_down.connect(_on_tooltip_mouse_exited)
	button.tooltip_text = ""
	if _has_tooltip_override:
		hover_tooltip.set_text(_tooltip_override)
	hover_tooltip.hide_tooltip()


## 设置自定义悬停提示文字。
func set_hover_text(value: String) -> void:
	_tooltip_override = value
	_has_tooltip_override = true
	if is_instance_valid(hover_tooltip):
		hover_tooltip.set_text(value)

## 允许悬停时显示提示。
func show_tooltip() -> void:
	_tooltip_allowed = true
	if is_instance_valid(hover_tooltip) and button.is_hovered():
		hover_tooltip.show_tooltip()

## 隐藏提示，直到再次允许显示。
func hide_tooltip() -> void:
	_tooltip_allowed = false
	if is_instance_valid(hover_tooltip):
		hover_tooltip.hide_tooltip()

## 闪烁悬停提示文字。
func flash_tooltip(times: int = 3) -> void:
	hover_tooltip.flash(times)

## 实际命中由按钮的鼠标信号决定，遮挡时会触发离开。
func _on_tooltip_mouse_entered() -> void:
	if _tooltip_allowed and button.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		hover_tooltip.show_tooltip()

func _on_tooltip_mouse_exited() -> void:
	hover_tooltip.hide_tooltip()
