class_name Rake extends Entity
## 钉耙

## 动画实际造成伤害时触发
signal impact

@export var animation_tree: AnimationTree

@export var body: Node2D

func _ready() -> void:
	if not is_restoring:
		animation_tree.active = true
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		playback.start(&"Trigger")
		animation_tree.advance(0.0)
		animation_tree.active = false

func save() -> Dictionary:
	var data := super.save()
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["animation_position"] = playback.get_current_play_position()
	data["body_position"] = body.position
	data["animation_active"] = animation_tree.active
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	body.position = data["body_position"]
	add_post_restore(func(_context: RestoreContext) -> void:
		animation_tree.active = true
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		playback.start(&"Trigger")
		animation_tree.set("parameters/StateMachine/Trigger/TimeSeek/seek_request", data["animation_position"])
		animation_tree.advance(0.0)
		animation_tree.active = data["animation_active"]
	)

func play_trigger() -> void:
	animation_tree.set("parameters/StateMachine/Trigger/TimeSeek/seek_request", 0.0)
	animation_tree.active = true

func _on_impact() -> void:
	if not is_restoring:
		impact.emit()
