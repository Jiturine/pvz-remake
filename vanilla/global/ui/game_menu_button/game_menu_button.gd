class_name GameMenuButton extends BasePanel
## 场景右上角的菜单或返回按钮

signal pressed

@export var button: TextureButton
@export var label: Label
@export var animation_player: AnimationPlayer

func setup(data: Dictionary) -> void:
	label.text = data.get("text", "菜单")

func enter(instant: bool = false) -> void:
	animation_player.play(&"enter")
	if instant:
		animation_player.seek(animation_player.current_animation_length, true)
		animation_player.pause()
	else:
		animation_player.advance(0.0)

func _on_pressed() -> void:
	pressed.emit()

func _ready() -> void:
	LawnAudio.button(button, &"gravebutton")
