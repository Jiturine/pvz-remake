class_name CobCannon extends Plant
## 玉米加农炮本体

enum AnimationState {
	Idle,
	Shooting,
	UnarmedIdle,
	Charge
}

## 炮弹脱离炮身时触发
signal projectile_launched

## 射击动画结束时触发
signal shooting_finished

## 充能音效帧到达时触发
signal charge_sound_requested

## 充能动画结束时触发
signal charge_finished

## 炮身被鼠标点击时触发
signal body_clicked

## 炮弹生成点，由场景配置。
@export var projectile_marker: Marker2D

## 动画中的玉米棒，就绪闪烁只影响该节点。
@export var cob_sprite: Sprite2D

var animation_state := AnimationState.UnarmedIdle

var idle_time_scale := 0.0

func _ready() -> void:
	if idle_time_scale <= 0.0:
		idle_time_scale = randf_range(10.0, 15.0) / 12.0
	_apply_idle_time_scale()
	if not is_restoring:
		_sync_animation_state_immediately()

func save() -> Dictionary:
	var data := super.save()
	data["idle_time_scale"] = idle_time_scale
	data["animation_state"] = animation_state
	if animation_tree.active:
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		var state: StringName = playback.get_current_node()
		if state in [&"Idle", &"Shooting", &"UnarmedIdle", &"Charge"]:
			data["animation_tree_state"] = state
			data["animation_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	idle_time_scale = data.get("idle_time_scale", idle_time_scale)
	_apply_idle_time_scale()
	animation_state = data.get("animation_state", AnimationState.UnarmedIdle)
	var state: StringName = data.get("animation_tree_state", [&"Idle", &"Shooting", &"UnarmedIdle", &"Charge"][animation_state])
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	var seek_node := "IdleTimeSeek" if state == &"Idle" else "TimeSeek"
	animation_tree.set("parameters/StateMachine/%s/%s/seek_request" % [state, seek_node], data.get("animation_position", 0.0))

## 设置炮弹就绪闪烁的灰度。
func set_ready_flash(channel: float) -> void:
	cob_sprite.modulate = Color(channel, channel, channel, 1.0)

## 返回炮弹生成点的世界坐标。
func get_projectile_launch_position() -> Vector2:
	return projectile_marker.global_position

func _sync_animation_state_immediately(sample_now := true) -> void:
	var playback := animation_tree.get(&"parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start([&"Idle", &"Shooting", &"UnarmedIdle", &"Charge"][animation_state])
	if sample_now:
		animation_tree.advance(0.0)

func _on_animation_shoot() -> void:
	projectile_launched.emit()

func _on_animation_shooting_end() -> void:
	shooting_finished.emit()

func _on_animation_charge_sound() -> void:
	charge_sound_requested.emit()

func _on_animation_charge_end() -> void:
	charge_finished.emit()
	
func _on_body_clicked():
	body_clicked.emit()

func _apply_idle_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
	animation_tree.set("parameters/StateMachine/UnarmedIdle/TimeScale/scale", idle_time_scale)
