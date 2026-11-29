class_name Cactus extends Plant
## 仙人掌

enum AnimationState { 
	Idle, 
	Shooting, 
	Rise, 
	IdleHigh, 
	ShootingHigh, 
	Lower 
}

@export var animation_state: AnimationState = AnimationState.Idle

## 子弹生成位置。
@export var projectile_marker: Marker2D

## 射击动画到达发射帧时发出。
signal animation_shoot

## 伸长动画结束时发出。
signal animation_rise_finished

## 缩短动画结束时发出。
signal animation_lower_finished

# 待机动画的随机播放倍率。
var idle_time_scale := 0.0

func _ready() -> void:
	if idle_time_scale <= 0.0:
		idle_time_scale = randf_range(10.0, 15.0) / 12.0
	_apply_idle_time_scale()
	
func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["idle_time_scale"] = idle_time_scale
	if animation_tree.active:
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		data["animation_tree_state"] = playback.get_current_node()
		data["animation_position"] = playback.get_current_play_position()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	idle_time_scale = data.get("idle_time_scale", idle_time_scale)
	_apply_idle_time_scale()
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state: StringName = data.get("animation_tree_state", &"Idle")
	playback.start(state, true)
	var seek_path := _seek_path_for_state(state)
	if not seek_path.is_empty():
		animation_tree.set(seek_path, data.get("animation_position", 0.0))

## 播放与当前高度对应的射击动画。
func play_shoot_animation() -> void:
	if animation_state == AnimationState.Idle:
		animation_state = AnimationState.Shooting
	elif animation_state == AnimationState.IdleHigh:
		animation_state = AnimationState.ShootingHigh

func _on_animation_shoot() -> void:
	animation_shoot.emit()
	if animation_state == AnimationState.Shooting:
		animation_state = AnimationState.Idle
	elif animation_state == AnimationState.ShootingHigh:
		animation_state = AnimationState.IdleHigh

func _on_animation_rise_finished() -> void:
	if animation_state == AnimationState.Rise:
		animation_state = AnimationState.IdleHigh
	animation_rise_finished.emit()

func _on_animation_lower_finished() -> void:
	if animation_state == AnimationState.Lower:
		animation_state = AnimationState.Idle
	animation_lower_finished.emit()


func start_rise() -> void:
	if animation_state == AnimationState.Idle:
		animation_state = AnimationState.Rise

## 播放缩短动画。
func start_lower() -> void:
	if animation_state == AnimationState.IdleHigh:
		animation_state = AnimationState.Lower

func _apply_idle_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
	animation_tree.set("parameters/StateMachine/IdleHigh/IdleHighTimeScale/scale", idle_time_scale)

func _seek_path_for_state(state: StringName) -> StringName:
	match state:
		&"Idle": return &"parameters/StateMachine/Idle/IdleTimeSeek/seek_request"
		&"IdleHigh": return &"parameters/StateMachine/IdleHigh/IdleHighTimeSeek/seek_request"
		&"Shooting": return &"parameters/StateMachine/Shooting/TimeSeek/seek_request"
		&"ShootingHigh": return &"parameters/StateMachine/ShootingHigh/TimeSeek/seek_request"
		&"Rise": return &"parameters/StateMachine/Rise/TimeSeek/seek_request"
		&"Lower": return &"parameters/StateMachine/Lower/TimeSeek/seek_request"
	return StringName()
