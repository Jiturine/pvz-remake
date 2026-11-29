class_name Dialog extends BasePanel
## 简短的消息弹窗，可配置单按钮/双按钮

## 当单按钮被点击时触发
signal single_button_pressed

## 当左边的按钮被点击时触发
signal left_button_pressed

## 当右边的按钮被点击时触发
signal right_button_pressed

## 弹窗标题
@export var title: Label

## 弹窗消息内容
@export var content: Label

@export var button_container: HBoxContainer

@export var button_template: Control

@export var background: Control

var single_button_control: Control

var left_button_control: Control

var right_button_control: Control

var _dragging: bool = false
var _drag_mouse_offset: Vector2

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and background.get_global_rect().has_point(event.global_position):
				_dragging = true
				_drag_mouse_offset = background.position - event.global_position
			else:
				_dragging = false
	elif event is InputEventMouseMotion:
		if _dragging:
			background.position = event.global_position + _drag_mouse_offset
			get_viewport().set_input_as_handled()


##  数据格式：
##  title 为弹窗标题
##	content 为弹窗消息正文
##	button_count 为按钮数量 (0/1/2)
##	button_text 为按钮文字，多个按钮用 ["左按钮文字", "右按钮文字"]
func setup(data: Dictionary) -> void:
	title.text = data.get("title", "")
	content.text = data.get("content", "")
	var button_count: int = data.get("button_count", 0)
	if button_count == 0:
		button_template.queue_free()
	elif button_count == 1:
		single_button_control = button_template
		var single_button := single_button_control.find_child("Button", true, false) as TextureButton
		single_button.pressed.connect(_on_single_button_pressed)
		(single_button.find_child("ButtonText", true, false) as Label).text = data.get("button_text", "")
	elif button_count == 2:
		left_button_control = button_template
		right_button_control = button_template.duplicate()
		button_container.add_child(right_button_control)
		var left_button := left_button_control.find_child("Button", true, false) as TextureButton
		var right_button:= right_button_control.find_child("Button", true, false) as TextureButton
		left_button.pressed.connect(_on_left_button_pressed)
		right_button.pressed.connect(_on_right_button_pressed)
		var button_texts := data.get("button_text", []) as Array
		(left_button.find_child("ButtonText", true, false) as Label).text = button_texts[0]
		(right_button.find_child("ButtonText", true, false) as Label).text = button_texts[1]
	else:
		push_error("不支持此按钮数量！")
		
func _on_single_button_pressed():
	Global.audio_manager.play_sfx(&"buttonclick")
	single_button_pressed.emit()

func _on_left_button_pressed():
	Global.audio_manager.play_sfx(&"buttonclick")
	left_button_pressed.emit()

func _on_right_button_pressed():
	Global.audio_manager.play_sfx(&"buttonclick")
	right_button_pressed.emit()

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"gravebutton")
	var text_container := title.get_parent() as Container
	text_container.minimum_size_changed.connect(_fit_text_height)
	_fit_text_height.call_deferred()

## 保留上方 36 像素与下方按钮区域，换行后的文字撑高弹窗。
func _fit_text_height() -> void:
	var text_container := title.get_parent() as Container
	background.size.y = maxf(background.custom_minimum_size.y,
		text_container.get_combined_minimum_size().y + 136.0)
