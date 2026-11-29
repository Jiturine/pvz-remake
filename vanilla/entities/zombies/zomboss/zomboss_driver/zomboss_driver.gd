class_name ZombossDriver extends Node2D
## 僵王本体，附着于机甲

enum AnimationState {
	Idle,
	Drive,
	Damage,
	Laugh,
	Death,
	Flag,
	FlagLoop,
}

var animation_state := AnimationState.Idle

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer
@export var effect_layer: EffectLayer

func _process(_delta: float) -> void:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var node := playback.get_current_node()
	if node in [&"Damage", &"Laugh"] and float(animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [node, node])) >= animation_player.get_animation(node).length:
		animation_state = AnimationState.Idle
	elif node in [&"Death", &"Flag"] and float(animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [node, node])) >= animation_player.get_animation(node).length:
		animation_state = AnimationState.Flag if node == &"Death" else AnimationState.FlagLoop

func save_visual() -> Dictionary:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var node := playback.get_current_node()
	var time := 0.0
	if node not in [&"", &"Start", &"End"]:
		time = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [node, node])
	return {"state": animation_state, "node": node, "time": time}

func restore_visual(data: Dictionary) -> void:
	animation_state = data.get("state", AnimationState.Idle)
	var node := StringName(data.get("node", &"Idle"))
	if node in [&"", &"Start", &"End"]:
		return
	(animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback).start(node, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % node, data.get("time", 0.0))
