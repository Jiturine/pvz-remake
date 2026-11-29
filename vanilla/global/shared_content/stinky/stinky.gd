class_name Stinky extends Entity
## 蜗牛

## 蜗牛被点击时触发。
signal clicked

## 转向动画结束时触发。
signal turn_finished

## 睡眠动画结束时触发
signal sleep_finished

## 唤醒动画结束时触发
signal wakeup_finished

enum AnimationState {
	Idle,
	Crawl,
	In,
	Out,
	Turn,
	Sleep,
}

@export var animation_state: AnimationState = AnimationState.Idle

@export var animation_tree: AnimationTree

@export var body: Node2D

@export var ground_marker: Sprite2D
@export var sleeping_zzz: SleepingZzz
@export var motion_trail: StinkyMotionTrail
@export var button: Button

@export var facing_right := false

@export var movement_animation_speed := 0.5:
	set(value):
		movement_animation_speed = value
		if animation_tree != null:
			animation_tree.set("parameters/StateMachine/Crawl/TimeScale/scale", value)
			animation_tree.set("parameters/StateMachine/Turn/TimeScale/scale", value)

const STATE_NAMES: Array[StringName] = [&"Idle", &"Crawl", &"In", &"Out", &"Turn", &"Sleep"]

func _ready() -> void:
	movement_animation_speed = movement_animation_speed
	set_facing_right(facing_right)
	if not is_restoring:
		sleeping_zzz.setup()
		set_animation_state(animation_state, false)

func save() -> Dictionary:
	var data := super.save()
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data.merge({
		"animation_state": animation_state,
		"animation_node": playback.get_current_node(),
		"animation_position": playback.get_current_play_position(),
		"movement_animation_speed": movement_animation_speed,
		"facing_right": facing_right,
		"chocolate_visual": motion_trail.emitting,
		"sleeping_zzz": sleeping_zzz.save(),
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data["animation_state"]
	movement_animation_speed = data["movement_animation_speed"]
	facing_right = data["facing_right"]
	motion_trail.emitting = bool(data.get("chocolate_visual", false))
	if data.has("sleeping_zzz"):
		sleeping_zzz.restore(data["sleeping_zzz"])
	add_post_restore(func(_context: RestoreContext) -> void:
		set_facing_right(facing_right)
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		var state: StringName = data["animation_node"]
		playback.start(state, true)
		animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data["animation_position"])
		animation_tree.advance(0.0)
	)

func set_animation_state(state: AnimationState, use_transition := true) -> void:
	if use_transition:
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		# Sleep是稳定姿势，正常入睡必须先完整播放In；醒来后默认回到爬行。
		if state == AnimationState.Sleep and playback.get_current_node() != &"Sleep":
			state = AnimationState.In
		elif state == AnimationState.Crawl and (animation_state == AnimationState.Sleep or playback.get_current_node() == &"Sleep"):
			state = AnimationState.Out
	animation_state = state
	if not use_transition:
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		playback.start(STATE_NAMES[state], true)
		animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % STATE_NAMES[state], 0.0)
		animation_tree.advance(0.0)


func set_facing_right(value: bool) -> void:
	facing_right = value
	body.scale.x = -absf(body.scale.x) if value else absf(body.scale.x)

func _on_turn_finished() -> void:
	if is_restoring:
		return
	if animation_state == AnimationState.Turn:
		animation_state = AnimationState.Crawl
	turn_finished.emit()

func _on_sleep_finished() -> void:
	if is_restoring:
		return
	if animation_state == AnimationState.In:
		animation_state = AnimationState.Sleep
	sleep_finished.emit()

func _on_wakeup_finished() -> void:
	if is_restoring:
		return
	if animation_state == AnimationState.Out:
		animation_state = AnimationState.Crawl
	wakeup_finished.emit()

func get_ground_x() -> float:
	return ground_marker.position.x

func show_sleeping(value: bool) -> void:
	sleeping_zzz.visible = value

func set_chocolate_visual(value: bool) -> void:
	motion_trail.emitting = value and animation_state == AnimationState.Crawl
	movement_animation_speed = 1.0 if value else 0.5

func _on_button_pressed() -> void:
	clicked.emit()
