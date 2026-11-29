class_name HelpScene extends Node2D
## 帮助纸条

@export var back_button: Button

@export var fade_overlay: ColorRect

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"gravebutton")
	fade_overlay.color.a = 1.0
	create_tween().set_trans(Tween.TRANS_LINEAR).tween_property(fade_overlay, "color:a", 0.0, 1.8)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _back() -> void:
	Global.scene_manager.change_scene(&"start_menu")
