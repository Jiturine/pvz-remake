class_name Hammer extends Node2D
## 锤子

enum AnimationState {
	WhackPose,
	WhackZombie,
	OpenPot
}

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

@export var animation_state: AnimationState = AnimationState.WhackPose

## 挥击动画应当攻击僵尸时触发
signal whack_zombie

## 开罐动画应当砸碎罐子时触发
signal open_pot

const WHACK_START_RATIO := 0.2


func _ready() -> void:
	show_whack_pose()


## 显示挥击动画结束时的静止姿势。
func show_whack_pose() -> void:
	animation_state = AnimationState.WhackPose
	animation_tree.advance(0.0)


## 从原版归一化进度 0.2 处开始播放一次挥击。
func play_whack() -> void:
	animation_state = AnimationState.WhackZombie
	animation_tree.set(&"parameters/StateMachine/WhackZombie/TimeSeek/seek_request",
		_get_whack_animation_length() * WHACK_START_RATIO)


## 从头播放一次开罐动画；真正开罐由动画末尾的语义事件通知玩法。
func play_open_pot() -> void:
	animation_state = AnimationState.OpenPot
	animation_tree.set(&"parameters/StateMachine/OpenPot/TimeSeek/seek_request", 0.0)
	animation_tree.advance(0.0)


func _get_whack_animation_length() -> float:
	var animation := animation_player.get_animation(&"WhackZombie")
	return animation.length if animation else 0.0

func _on_whack_zombie() -> void:
	whack_zombie.emit()

func _on_open_pot() -> void:
	open_pot.emit()
