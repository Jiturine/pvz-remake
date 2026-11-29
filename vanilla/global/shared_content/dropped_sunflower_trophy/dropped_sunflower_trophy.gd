class_name DroppedSunflowerTrophy extends DroppedAward
## 可领取的向日葵奖杯

enum Type {
	Silver,
	Gold,
}

@export var icon: Sprite2D
@export var silver_texture: Texture2D
@export var gold_texture: Texture2D
@export var type := Type.Silver:
	set(value):
		type = value
		if is_node_ready():
			_update_icon()

func _init() -> void:
	pickup_sfx = &"tap2"

func _ready() -> void:
	_update_icon()
	super._ready()

func save() -> Dictionary:
	var data := super.save()
	data["type"] = type
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	type = data["type"]

func _update_icon() -> void:
	icon.texture = silver_texture if type == Type.Silver else gold_texture
