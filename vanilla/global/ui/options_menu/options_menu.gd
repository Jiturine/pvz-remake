class_name OptionsMenu extends BasePanel
## 主菜单中的选项菜单。

signal music_volume_changed(value: float)

signal sfx_volume_changed(value: float)

signal fullscreen_toggled(value: bool)

var _dragging: bool = false
var _drag_mouse_offset: Vector2

@export var board: TextureRect

## 音乐音量控制条
@export var music_volume: HSlider

## 音效音量控制条
@export var sfx_volume: HSlider

## 全屏选项
@export var fullscreen: CheckBox

## 设置按钮
@export var settings_button: Button

func _ready() -> void:
	sfx_volume.drag_ended.connect(func(changed: bool) -> void:
		if changed: Global.audio_manager.play_sfx(&"buttonclick")
	)
	LawnAudio.buttons.call_deferred(self, &"gravebutton")
	music_volume.set_value_no_signal(Global.settings.get_value(&"vanilla:audio/music_volume"))
	sfx_volume.set_value_no_signal(Global.settings.get_value(&"vanilla:audio/sfx_volume"))
	fullscreen.set_pressed_no_signal(Global.settings.get_value(&"vanilla:video/fullscreen"))
	Global.settings.setting_changed.connect(_on_setting_changed)


func _on_setting_changed(id: StringName, value: Variant) -> void:
	match id:
		&"vanilla:audio/music_volume": music_volume.set_value_no_signal(value)
		&"vanilla:audio/sfx_volume": sfx_volume.set_value_no_signal(value)
		&"vanilla:video/fullscreen": fullscreen.set_pressed_no_signal(value)

func _on_board_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = true
				_drag_mouse_offset = board.position - event.global_position
			else:
				_dragging = false
	elif event is InputEventMouseMotion:
		if _dragging:
			board.position = event.global_position + _drag_mouse_offset

func _on_confirm_button_pressed() -> void:
	Global.settings.save()
	request_close()


func _on_settings_button_pressed() -> void:
	Global.ui_manager.open_panel("settings_panel")

func _on_credits_button_pressed() -> void:
	Global.settings.save()
	if Global.scene_manager.change_scene(&"credits"):
		request_close()

func _on_music_volume_value_changed(value: float) -> void:
	Global.settings.set_value(&"vanilla:audio/music_volume", value)
	music_volume_changed.emit(value)

func _on_sfx_volume_value_changed(value: float) -> void:
	Global.settings.set_value(&"vanilla:audio/sfx_volume", value)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		Global.audio_manager.play_sfx(&"buttonclick")
	sfx_volume_changed.emit(value)

func _on_fullscreen_toggled(value: bool) -> void:
	Global.settings.set_value(&"vanilla:video/fullscreen", value)
	fullscreen_toggled.emit(value)
