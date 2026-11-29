class_name ZenGardenShopButton extends BasePanel
## 禅境花园界面的商店按钮

signal pressed

@export var button: TextureButton

func _on_pressed():
	pressed.emit()

func _ready() -> void:
	LawnAudio.button(button, &"tap")
