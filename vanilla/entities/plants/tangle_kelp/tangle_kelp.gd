class_name TangleKelp extends Plant
## 缠绕海草

enum AnimationState {
	Idle,
	IdleAquarium,
}

@export var animation_state: AnimationState = AnimationState.Idle

var idle_time_scale := 0.0


## 水族馆使用原版独立的水下待机，不启动缠绕攻击。
func show_aquarium_idle() -> void:
	animation_state = AnimationState.IdleAquarium
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"IdleAquarium", true)
	animation_tree.advance(0.0)

func _ready() -> void:
	if idle_time_scale <= 0.0:
		idle_time_scale = randf_range(10.0, 15.0) / 12.0
	animation_tree.set("parameters/StateMachine/Idle/TimeScale/scale", idle_time_scale)
	animation_tree.set("parameters/StateMachine/IdleAquarium/TimeScale/scale", idle_time_scale)

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["idle_time_scale"] = idle_time_scale
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", AnimationState.Idle)
	idle_time_scale = data.get("idle_time_scale", idle_time_scale)
	animation_tree.set("parameters/StateMachine/Idle/TimeScale/scale", idle_time_scale)
	animation_tree.set("parameters/StateMachine/IdleAquarium/TimeScale/scale", idle_time_scale)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start([&"Idle", &"IdleAquarium"][animation_state], true)
