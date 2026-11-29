class_name GardenSwitch extends BasePanel
## 花园切换箭头

signal pressed

@export var button: TextureButton
@export var hover_tooltip: HoverTooltip

func _ready() -> void:
	button.mouse_entered.connect(hover_tooltip.show_tooltip)
	button.mouse_exited.connect(hover_tooltip.hide_tooltip)
	button.button_down.connect(hover_tooltip.hide_tooltip)
	button.visibility_changed.connect(hover_tooltip.hide_tooltip)
	hover_tooltip.hide_tooltip()

func _on_pressed() -> void:
	Global.audio_manager.play_sfx(&"tap")
	pressed.emit()
