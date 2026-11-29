class_name WateringCan extends Entity
## 浇水壶

## 动画播放到应当触发浇水时发出
signal water_trigger

enum AnimationState {
	Water,
	WaterArea,
}

@export var animation_state: AnimationState

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

## 播放浇水，[param area] 为 true 表示范围浇水
func start_use(area := false) -> void:
	animation_state = AnimationState.WaterArea if area else AnimationState.Water
	var state: StringName = &"WaterArea" if area else &"Water"
	animation_player.active = true
	animation_tree.active = true
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, 0.0)
	animation_tree.advance(0)

func _on_water_trigger():
	water_trigger.emit()
	queue_free()
