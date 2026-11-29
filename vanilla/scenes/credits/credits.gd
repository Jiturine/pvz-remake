class_name Credits extends Control
## 鸣谢MV

var _credits_text: Dictionary = TextSerializer.load_file("res://vanilla/scenes/credits/credits_text.yaml")

const MANIFEST := preload("res://vanilla/global/credits/credits_manifest.tres")
const MAIN_FPS := 7.0

## 保持原版800×600构图的舞台，随当前窗口等比缩放。
@export var stage: Node2D
## 舞台裁剪窗口，避免原版移出画面的演员进入宽屏黑边。
@export var frame: Control
## 原版在reanim之外绘制的舞台背景效果。
@export var scenery: CreditsScenery
## 光芒和僵尸头过场。
@export var wipes: CreditsWipes
## 原版歌曲的独立播放节点，不改变全局音乐偏好。
@export var music: AudioStreamPlayer
## 歌曲之外的尖叫和海豚入场音效。
@export var extra_audio: AudioStreamPlayer
## 歌词上的大脑节拍提示。
@export var brain: Sprite2D
## MV结束后的工作人员名单。
@export var final_credits: CreditsRoll
## 黑色过场遮罩。
@export var fade: ColorRect
## 对应原版Credits_Strobe的短促白色闪光。
@export var strobe: ColorRect
## 重播和返回菜单的按钮容器。
@export var end_buttons: Control
## 重播按钮。
@export var replay_button: Button
## 返回主菜单按钮。
@export var menu_button: Button
## 完成播放时发出，可用于其他入口。
signal finished

# 原版编排数据，运行时不访问本地原版目录。
var _manifest: Dictionary
var _clip: CreditsReanimation
var _segment := -1
var _time := 0.0
var _duration := 0.0
var _end_time := -1.0
var _paused := false
var _pause_dialog: Dialog
var _heads: Array[Texture2D] = []
var _wink: Texture2D
var _previous_global_bgm_pause := false


func _ready() -> void:
	_manifest = JSON.parse_string(MANIFEST.get_meta("manifest"))
	CreditsReanimation.prepare_resources(_manifest)
	wipes.configure(_manifest.wipes)
	_build_final_credits()
	replay_button.text = _credits_text.TEXT.CREDITS_REPLAY_BUTTON
	menu_button.text = _credits_text.TEXT.CREDITS_MAIN_MENU_BUTTON
	replay_button.button_down.connect(Global.audio_manager.play_sfx.bind(&"tap"))
	menu_button.button_down.connect(Global.audio_manager.play_sfx.bind(&"gravebutton"))
	assert(_manifest.missing.is_empty(), "MV缺少附属动画：%s" % str(_manifest.missing))
	for index in range(1, 6):
		_heads.append(_load_image("res://vanilla/scenes/credits/images/SunFlower_head_sing%d.png" % index))
	_wink = _load_image("res://vanilla/scenes/credits/images/SunFlower_head_wink.png")
	brain.texture = _load_image("res://vanilla/scenes/credits/images/brain.png")
	music.stream = load("res://vanilla/scenes/credits/ZombiesOnYourLawn.ogg") as AudioStream
	var last: Dictionary = _manifest.segments.back()
	_duration = float(last.start) + float(_manifest.assets[last.asset].frames) / MAIN_FPS
	_layout_stage()
	# 全局BGM保留原曲及暂停状态，退出MV时恢复；MV只播放自己的歌曲。
	_previous_global_bgm_pause = Global.audio_manager.bgm_player.stream_paused
	Global.audio_manager.bgm_player.stream_paused = true
	replay()


func _exit_tree() -> void:
	if is_instance_valid(_pause_dialog):
		Global.ui_manager.close_panel_instance(_pause_dialog)
	CreditsReanimation.release_resources()
	Global.audio_manager.bgm_player.stream_paused = _previous_global_bgm_pause


func _load_image(path: String) -> Texture2D:
	return load(path) as Texture2D


func _layout_stage() -> void:
	var factor := minf(size.x / 800.0, size.y / 600.0)
	frame.scale = Vector2.ONE * factor
	frame.position = (size - Vector2(800, 600) * factor) / 2.0


## 从歌曲开头重新播放，清除上一轮演员与结尾状态。
func replay() -> void:
	_paused = false
	_end_time = -1.0
	end_buttons.hide()
	final_credits.hide()
	fade.hide()
	music.stream_paused = false
	music.play()
	seek(0.0)


## 跳转到歌曲的指定秒数，并同步主片段及所有附属动作。
func seek(seconds: float) -> void:
	_time = clampf(seconds, 0.0, _duration)
	if _time < _duration:
		_end_time = -1.0
		end_buttons.hide()
		final_credits.hide()
		fade.hide()
	extra_audio.stop()
	if music.playing: music.seek(_time)
	_sample_movie()


func _process(delta: float) -> void:
	if _paused: return
	if _end_time >= 0.0:
		_end_time += delta
		_update_final_credits()
		return
	# 输出延迟修正使画面对应真正送到扬声器的歌曲位置。
	var previous := _time
	_time = maxf(music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency(), 0.0) if music.playing else _time + delta
	_update_extra_audio(previous)
	_sample_movie()


func _update_extra_audio(previous: float) -> void:
	var scream_start := _cue_time(0, 330.0)
	var scream_end := _cue_time(0, 336.0)
	if previous < scream_start and _time >= scream_start:
		extra_audio.stream = preload("res://vanilla/audio/sfx/scream.ogg")
		extra_audio.play()
	if previous < scream_end and _time >= scream_end:
		extra_audio.stop()
	var dolphin_time := _cue_time(2, 65.0)
	if previous < dolphin_time and _time >= dolphin_time:
		extra_audio.stream = preload("res://vanilla/audio/sfx/dolphin_appears.ogg")
		extra_audio.play()


func _cue_time(segment: int, local_frame: float) -> float:
	return float(_manifest.segments[segment].start) + local_frame / MAIN_FPS


func _sample_movie() -> void:
	var segment := 0
	for index in _manifest.segments.size():
		if _time >= float(_manifest.segments[index].start): segment = index
	if segment != _segment:
		if is_instance_valid(_clip): _clip.free()
		_segment = segment
		_clip = CreditsReanimation.new()
		stage.add_child(_clip)
		_clip.configure(_manifest.segments[segment].asset, _manifest)
		_clip.assign_stage_layers()
	var segment_data: Dictionary = _manifest.segments[segment]
	var local_seconds := _time - float(segment_data.start)
	var local_frame := local_seconds * MAIN_FPS
	var lyric_frame := local_frame + float(segment_data.word_offset) - 1.0
	_clip.sample(local_seconds, MAIN_FPS, true, true)
	scenery.sample(_clip, segment, local_seconds, local_frame, _time)
	wipes.sample(segment, local_seconds)
	strobe.color.a = 0.0
	for cue: float in _manifest.strobes[segment]:
		var age := local_seconds - cue / MAIN_FPS
		if age >= 0.0 and age < 0.06: strobe.color.a = 0.5
	_update_singing(lyric_frame, local_frame)
	if _time >= _duration and _end_time < 0.0:
		_end_time = 0.0
		brain.hide()
		final_credits.show()
		fade.show()
		_update_final_credits()
		finished.emit()


func _update_singing(frame: float, local_frame: float) -> void:
	var before: Array = []
	var after: Array = []
	for cue: Array in _manifest.mouth_timing:
		if cue[0] > frame:
			after = cue
			break
		before = cue
	brain.hide()
	var head := 0
	if not before.is_empty() and not after.is_empty():
		var fraction := clampf((frame - float(before[0])) / (float(after[0]) - float(before[0])), 0.0, 1.0)
		var eased := fraction * fraction * (3.0 - 2.0 * fraction)
		# 原版EaseInOut连续应用两次S曲线，BounceFastMiddle则为平方三角曲线。
		eased = eased * eased * (3.0 - 2.0 * eased)
		var bounce := 1.0 - absf(2.0 * fraction - 1.0)
		bounce *= bounce
		var brain_type := String(after[3])
		var x0 := float(before[2]) - 15.0
		var x1 := float(after[2]) - 15.0
		var y := lerpf(505.0, 485.0, bounce)
		match brain_type:
			"FLY_ON": x0 = -50.0
			"FAST_ON":
				x0 = float(after[2]) - 50.0
				y = lerpf(485.0, 505.0, eased)
			"FLY_OFF": x1 = 850.0
			"FAST_OFF":
				x1 = float(before[2]) + 25.0
				y = lerpf(505.0, 485.0, eased)
		var show_brain := brain_type in ["FLY_ON", "FAST_ON", "FLY_OFF", "FAST_OFF"] or String(before[3]) in ["FLY_ON", "FAST_ON", "NEXT_WORD"]
		brain.visible = show_brain
		brain.position = Vector2(lerpf(x0, x1, eased), y)
		if before[1] != "OFF":
			if frame - float(before[0]) < 0.2 or float(after[0]) - frame < 0.4: head = 1
			else: head = {"AA": 2, "EE": 3, "AW": 4, "OH": 5}.get(before[1], 0)
	for clip in _clip.get_clips():
		if clip.asset_id != "sunflower": continue
		clip.sample_blink(fposmod(_time, 7.0) if _time >= 7.0 and not (_segment == 2 and local_frame > 200.0) else -1.0)
		if _segment == 2 and local_frame > 255.0:
			clip.override_texture("SunFlower_head", _wink)
		elif head > 0:
			clip.override_texture("SunFlower_head", _heads[head - 1])


func _update_final_credits() -> void:
	end_buttons.visible = _end_time >= 0.5
	fade.color.a = 1.0 - clampf((_end_time - 0.5) / 0.5, 0.0, 1.0)
	final_credits.position.y = 600.0 - fposmod(floorf(_end_time * 30.0), final_credits.size.y + 600.0)
	final_credits.queue_redraw()


## 弹窗打开后，确认键继续播放，取消键选择主菜单，与原版对话框一致。
func _input(event: InputEvent) -> void:
	if not _paused or not is_instance_valid(_pause_dialog): return
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Y]:
		_resume_credits()
	elif event.keycode in [KEY_ESCAPE, KEY_N]:
		_return_to_menu()
	else: return
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode not in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: return
	_pause_credits()
	get_viewport().set_input_as_handled()


func _return_to_menu() -> void:
	Global.scene_manager.change_scene(&"start_menu")


func _on_replay_button_pressed() -> void:
	replay()

## 原版三个暂停键共用弹窗；返回菜单必须由弹窗明确选择。
func _pause_credits() -> void:
	if _paused:
		return
	_paused = true
	music.stream_paused = true
	extra_audio.stop()
	Global.audio_manager.play_sfx(&"pause")
	var text: Dictionary = _credits_text.TEXT
	_pause_dialog = Global.ui_manager.open_panel(&"dialog", {
		"title": text.CREDITS_PAUSE_HEADER, "content": text.CREDITS_PAUSE_BODY,
		"button_count": 2,
		"button_text": [text.CREDITS_RESUME_BUTTON, text.MAIN_MENU_BUTTON],
	}) as Dialog
	if _pause_dialog == null:
		_resume_credits()
		return
	_pause_dialog.left_button_pressed.connect(_resume_credits, CONNECT_ONE_SHOT)
	_pause_dialog.right_button_pressed.connect(_return_to_menu, CONNECT_ONE_SHOT)

func _resume_credits() -> void:
	if is_instance_valid(_pause_dialog):
		Global.ui_manager.close_panel_instance(_pause_dialog)
	_pause_dialog = null
	_paused = false
	music.stream_paused = false

## 名单内容、分段、行距和左右列位置均采用参考源码的年度版实现。
func _build_final_credits() -> void:
	final_credits.rebuild()
