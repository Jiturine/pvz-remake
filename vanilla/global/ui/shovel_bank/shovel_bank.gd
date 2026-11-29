class_name ShovelBank extends ToolBank
## 关卡顶部的铲子架

@export var stored_shovel: TextureRect
@export var cursor_shovel: TextureRect
@export var tutorial_arrow: TextureRect
@export var tutorial_arrow_animation: AnimationPlayer

@export var cursor_draw_offset := Vector2(-15.0, -65.0)

signal shovel_clicked

var selected: bool = false

func _process(_delta: float) -> void:
	if selected:
		_update_cursor_position()

## 切换铲子的拿起状态
func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	stored_shovel.visible = not selected
	if selected:
		cursor_shovel.show()
		_update_cursor_position()
	else:
		cursor_shovel.hide()

func _update_cursor_position() -> void:
	cursor_shovel.position = get_viewport().get_mouse_position() + cursor_draw_offset

func _on_shovel_button_pressed() -> void:
	shovel_clicked.emit()


func show_tutorial_arrow() -> void:
	tutorial_arrow.show()
	tutorial_arrow_animation.play(&"point")


func hide_tutorial_arrow() -> void:
	tutorial_arrow.hide()
	tutorial_arrow_animation.stop()
