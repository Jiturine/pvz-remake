@abstract class_name ZenToolBank extends ToolBank
## 花园工具架

## 架内静态工具图像。
@export var stored_tool: TextureRect

## 与架内工具相同的静态鼠标图像；使用效果不属于工具架。
@export var cursor_tool: TextureRect

## 可选的消耗品数量标签。
@export var count_label: Label

## 工具唯一标识，由具体工具架指定，花园控制器解释。
var tool_id: StringName

## 鼠标预览相对点击位置的绘制偏移。
@export var cursor_draw_offset := Vector2.ZERO

## 玩家点击工具架，由外部决定是否拿起。
signal tool_clicked(tool_id: StringName)

## 工具被拿起或放下时触发。
signal selection_changed(value: bool)

## 当前是否拿起工具。
var selected := false

## 切换工具拿起状态；互斥选择由花园控制器管理。
func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	stored_tool.visible = not value
	cursor_tool.visible = value
	if value:
		_update_cursor()
	selection_changed.emit(value)

## 设置数量；负数隐藏标签，适用于非消耗工具。
func set_count(value: int) -> void:
	if count_label:
		count_label.visible = value >= 0
		count_label.text = str(maxi(value, 0))

func _process(_delta: float) -> void:
	if selected:
		_update_cursor()

func _update_cursor() -> void:
	cursor_tool.position = get_viewport().get_mouse_position() + cursor_draw_offset

func _on_button_pressed() -> void:
	tool_clicked.emit(tool_id)
