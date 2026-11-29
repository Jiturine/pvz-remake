class_name WateringCanBank extends ZenToolBank
## 浇水壶工具架

@export var golden_texture: Texture2D

@export var normal_texture: Texture2D

@export var golden_reticle: Sprite2D

func _init() -> void:
	tool_id = &"watering_can"

func set_golden(value: bool) -> void:
	var texture: Texture2D = golden_texture if value else normal_texture
	stored_tool.texture = texture
	cursor_tool.texture = texture
	golden_reticle.visible = value
