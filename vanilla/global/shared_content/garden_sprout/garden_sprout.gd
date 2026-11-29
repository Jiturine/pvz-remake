class_name GardenSprout extends Entity
## 花园幼苗

@export var animation_tree: AnimationTree

func show_idle() -> void:
	animation_tree.active = true
	(animation_tree.get(&"parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback).start(&"IdleNoFlower")
