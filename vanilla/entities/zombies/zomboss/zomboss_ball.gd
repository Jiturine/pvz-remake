class_name ZombossBall extends Entity
## 僵王的冰火球

enum AnimationState {
	Form,
	Roll,
}

enum Type {
	Fire,
	Ice,
}

## 外观阶段直接读取动画树，成形结束后自动进入滚动。
var animation_state: AnimationState:
	get:
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		return AnimationState.Roll if playback.get_current_node() == &"Roll" else AnimationState.Form

@export var type: Type = Type.Ice

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

@export var ground_node: Node2D

@export var destroy_effect_marker: Marker2D

@export var trail_marker: Marker2D

@export var body: CanvasGroup

## 保存成形或滚动动画的位置。
func save() -> Dictionary:
	var data := super.save()
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var node := playback.get_current_node()
	data["animation_node"] = node
	if node not in [&"", &"Start", &"End"]:
		data["animation_time"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [node, node])
	return data

## 恢复动画状态与播放位置。
func restore(data: Dictionary) -> void:
	super.restore(data)
	var node := StringName(data.get("animation_node", &"Form"))
	if node in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(node, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % node, data.get("animation_time", 0.0))

func sample_ground_motion() -> float:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if playback.get_current_node() != &"Roll":
		return 0.0
	var motion := GroundTrackMotion.sample_leaf(animation_tree, animation_player,
		"StateMachine/Roll/Roll", NodePath("Body/BodyCorrect/_ground:position"))
	return motion * (ground_node.get_parent() as Node2D).global_transform.x.x
