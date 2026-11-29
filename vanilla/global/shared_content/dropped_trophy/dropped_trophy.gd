class_name DroppedTrophy extends DroppedAward
## 普通关卡奖杯

@export var icon: Sprite2D
@export var trophy_texture: Texture2D

func _init() -> void:
	pickup_sfx = &"tap2"

func _ready() -> void:
	icon.texture = trophy_texture
	super._ready()
