class_name CrazyDave extends Entity
## 疯狂戴夫

## 进入动画结束并切换到待机时发出。
signal entered

## 离场动画结束并隐藏戴夫时发出。
signal left

## 一次语义动作结束时发出，并携带结束后的状态。
signal action_finished(state: AnimationState)

## 与 AnimationTree 节点一一对应的动画状态。
enum AnimationState {
	Off,
	Enter,
	EnterHanding,
	EnterUp,
	Idle,
	IdleHanding,
	SmallTalk,
	MediumTalk,
	Blahblah,
	TalkHanding,
	Grab,
	Crazy,
	Leave,
}

## 说话动作；Auto 按原版文字长度选择。
enum TalkStyle {
	Small,
	Medium,
	Long,
	Auto,
	Crazy,
}

## 管理戴夫主体状态与眨眼叠加的动画树。
@export var animation_tree: AnimationTree

## 显示戴夫台词的气泡。
@export var speech_bubble: CrazyDaveSpeechBubble
@export var dialogue_layer: CanvasLayer

## 表示手持物位置的节点
@export var handing_item_marker: Marker2D

## Grab 动画专用部件，再次进场时隐藏。
@export var grab_parts: Array[CanvasItem] = []

## 当前动画状态，AnimationTree 的转换表达式直接读取此属性。
var animation_state := AnimationState.Off

var _playback: AnimationNodeStateMachinePlayback

var _blink_time_left := 0.0

var _handing_visual: Node2D
var _voice_sfx: StringName
var _voice_playback := -1

# 被抓走不是普通离场；Grab结束时直接隐藏，不再显示待机。
var _grabbed := false


func _ready() -> void:
	_playback = animation_tree.get(&"parameters/StateMachine/playback")
	animation_tree.active = true
	speech_bubble.clear_message()
	hide()
	_reset_blink_timer()

func _process(delta: float) -> void:
	# 气泡跨 CanvasLayer 显示，保持原有世界位置并跟随戴夫显隐。
	dialogue_layer.transform = get_global_transform()
	dialogue_layer.visible = is_visible_in_tree()
	if animation_state not in [AnimationState.Idle, AnimationState.IdleHanding,
			AnimationState.SmallTalk, AnimationState.MediumTalk,
			AnimationState.Blahblah, AnimationState.TalkHanding]:
		return
	_blink_time_left -= delta
	if _blink_time_left <= 0.0:
		animation_tree.set(&"parameters/BlinkOneShot/request",
			AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_reset_blink_timer()

## 戴夫进入画面；[param handing] 为 true 时使用手持物品姿态
func enter(handing: bool = false, from_below: bool = false) -> void:
	for part in grab_parts:
		part.hide()
	if from_below:
		animation_state = AnimationState.EnterUp
	elif handing:
		animation_state = AnimationState.EnterHanding
	else:
		animation_state = AnimationState.Enter
	animation_tree.advance(0.0)
	show()

## 显示纯文本台词；动作、语音及是否播放声音由调用方明确指定。
func talk(message: String, style := TalkStyle.Auto, handing: bool = false,
		voice_override: StringName = &"", play_sound := true) -> void:
	speech_bubble.show_message(message.strip_edges())
	if style == TalkStyle.Auto:
		var length := message.to_utf8_buffer().size()
		style = TalkStyle.Small if length < 23 else (TalkStyle.Medium if length < 52 else TalkStyle.Long)
	var voice := voice_override
	if voice.is_empty():
		if handing:
			voice = &"dave_long"
		else:
			match style:
				TalkStyle.Small: voice = &"dave_short"
				TalkStyle.Long: voice = &"dave_extralong"
				TalkStyle.Crazy: voice = &"dave_crazy"
				_: voice = &"dave_long"
	if play_sound:
		_play_voice(voice)
	if handing:
		animation_state = AnimationState.TalkHanding
	else:
		set_handing_visual(null)
		match style:
			TalkStyle.Small: animation_state = AnimationState.SmallTalk
			TalkStyle.Long: animation_state = AnimationState.Blahblah
			TalkStyle.Crazy: animation_state = AnimationState.Crazy
			_: animation_state = AnimationState.MediumTalk
	# 连续台词使用同一动作时保持播放，避免悬停商品时反复跳回第一帧。
	var target: StringName = AnimationState.keys()[animation_state]
	if _playback.get_current_node() != target:
		_playback.travel(target)


## 回到对应待机动画；对话文字会保留到显式清除或离场。
func idle(handing: bool = false) -> void:
	animation_state = AnimationState.IdleHanding if handing else AnimationState.Idle

## 替换气泡文字而不改变当前动画
func set_message(message: String) -> void:
	speech_bubble.show_message(message)

## 清空并隐藏当前气泡
func clear_message() -> void:
	_stop_voice()
	speech_bubble.clear_message()

## 播放拿取物品动作
func grab() -> void:
	animation_state = AnimationState.Grab

## 播放僵王关被抓走的动画，结束后隐藏并发出left。
func get_grabbed() -> void:
	clear_message()
	_grabbed = true
	grab()

## 播放戴夫的夸张动作
func act_crazy() -> void:
	_play_voice(&"dave_crazy")
	animation_state = AnimationState.Crazy
	_playback.travel(&"Crazy")

## 设置跟随手部动画运动的展示物；传入 null 时移除当前展示物。
func set_handing_visual(visual: Node2D, offset := Vector2.ZERO, display_scale := Vector2.ONE * 1.2) -> void:
	if is_instance_valid(_handing_visual):
		_handing_visual.queue_free()
	_handing_visual = visual
	if visual == null:
		return
	handing_item_marker.add_child(visual)
	visual.position = offset
	visual.scale = display_scale

## 播放离场动画，结束后隐藏节点与气泡。
func leave() -> void:
	_stop_voice()
	if animation_state == AnimationState.Off or animation_state == AnimationState.Leave:
		return
	animation_state = AnimationState.Leave


func _update_completed_action() -> void:
	# 在动画树应用本帧姿态后判断完成，避免把切换前的待机误判为动作结束。
	if not _playback.get_travel_path().is_empty():
		return
	var current := _playback.get_current_node()
	match animation_state:
		AnimationState.Enter, AnimationState.EnterUp:
			if current == &"Idle":
				animation_state = AnimationState.Idle
				entered.emit()
				action_finished.emit(animation_state)
		AnimationState.EnterHanding:
			if current == &"IdleHanding":
				animation_state = AnimationState.IdleHanding
				entered.emit()
				action_finished.emit(animation_state)
		AnimationState.SmallTalk, AnimationState.MediumTalk, AnimationState.Blahblah, \
				AnimationState.Crazy:
			if current == &"Idle":
				animation_state = AnimationState.Idle
				action_finished.emit(animation_state)
		AnimationState.TalkHanding:
			if current == &"IdleHanding":
				animation_state = AnimationState.IdleHanding
				action_finished.emit(animation_state)

func _on_grab_animation_finished() -> void:
	if animation_state != AnimationState.Grab:
		return
	if _grabbed:
		_grabbed = false
		_finish_departure()
	else:
		animation_state = AnimationState.Idle
		action_finished.emit(animation_state)

func _on_leave_animation_finished() -> void:
	if animation_state != AnimationState.Leave:
		return
	_finish_departure()
	action_finished.emit(AnimationState.Off)

func _finish_departure() -> void:
	animation_state = AnimationState.Off
	speech_bubble.clear_message()
	hide()
	left.emit()

func _reset_blink_timer() -> void:
	_blink_time_left = randf_range(4.0, 8.0)

func _play_voice(sound: StringName) -> void:
	_stop_voice()
	_voice_sfx = sound
	_voice_playback = Global.audio_manager.play_sfx(sound)

func _stop_voice() -> void:
	if _voice_playback >= 0:
		Global.audio_manager.stop_sfx(_voice_sfx, _voice_playback)
		_voice_playback = -1

func _exit_tree() -> void:
	_stop_voice()
