class_name GameRewind extends BasePanel
## 游戏内相关的提示信息

@export var ready_set_plant_animation_player: AnimationPlayer

@export var ready_set_plant_node: Node2D

@export var approaching_animation_player: AnimationPlayer

@export var approaching_node: Node2D

@export var final_wave_animation_player: AnimationPlayer

@export var final_wave_node: Node2D

@export var zombies_won_node: Node2D

@export var zombies_won_animation_player: AnimationPlayer


func _ready() -> void:
	zombies_won_node.hide()

## 显示关卡开始前的准备种植
func ready_set_plant():
	Global.audio_manager.play_sfx(&"ready_set_plant")
	ready_set_plant_node.show()
	ready_set_plant_animation_player.play("ready_set_plant")
	await ready_set_plant_animation_player.animation_finished
	ready_set_plant_node.hide()

## 显示一大波僵尸即将来袭
func approaching():
	approaching_node.show()
	approaching_animation_player.play("approaching")
	await approaching_animation_player.animation_finished
	approaching_node.hide()

## 显示最后一波
func final_wave():
	final_wave_node.show()
	final_wave_animation_player.play("final_wave")
	var sound_delay := create_tween()
	sound_delay.tween_interval(0.6)
	sound_delay.tween_callback(Global.audio_manager.play_sfx.bind(&"final_wave"))
	await final_wave_animation_player.animation_finished
	final_wave_node.hide()

## 显示失败动画
func zombies_won():
	zombies_won_node.show()
	zombies_won_animation_player.play("ZombiesWon", -1, 0.5)
	await zombies_won_animation_player.animation_finished
