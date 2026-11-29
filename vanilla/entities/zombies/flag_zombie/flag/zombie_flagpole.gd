class_name ZombieFlagPole extends Node2D
## 旗帜僵尸的旗帜

@export var broken_flag_texture: Texture2D

@export var flag_sprite: Sprite2D

@export var animation_player: AnimationPlayer

func _ready() -> void:
	if not animation_player.is_playing():
		animation_player.play(&"flag")

func save() -> Dictionary:
	return {
		"animation_position": animation_player.current_animation_position
	}

func restore(data: Dictionary) -> void:
	animation_player.play(&"flag")
	animation_player.seek(data["animation_position"], true)

func set_broken_texture() -> void:
	flag_sprite.texture = broken_flag_texture
