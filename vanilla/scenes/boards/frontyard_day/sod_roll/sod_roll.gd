class_name SodRoll extends Node2D
## 播放一条草皮卷的视觉动画

@export var animation_player: AnimationPlayer

func play_roll() -> void:
	show()
	animation_player.play("Roll")

func stop_roll() -> void:
	animation_player.stop()
	hide()
