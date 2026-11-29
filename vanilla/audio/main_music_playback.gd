class_name MainMusicPlayback
## 原声带播放控制器

## 原版编曲阶段。
enum BurstState {
	Off,
	Starting,
	On,
	Finishing,
}

enum DrumsState {
	Off,
	OnQueued,
	On,
	OffQueued,
	Fading,
}

var burst_state := BurstState.Off
var drums_state := DrumsState.Off
var burst_time_left := 0.0
var drums_time_left := 0.0
var queued_order := -1
var _night_player: AudioStreamPlayer
var _main_volume := 1.0
var _drums_volume := 0.0
var _fade_volume := 0.0

# 只有这五首场地曲目响应战况，其余曲目保持完整播放。
const DYNAMIC_TUNES := [&"grasswalk", &"moongrains", &"watery_graves", &"rigor_mormist", &"graze_the_roof"]

# 当前选中的逻辑曲目。所有关卡音乐共用 mainmusic.it，因此不能用
# AudioManager.current_bgm 区分模块中的具体曲目。
var _selected_bgm: StringName = &""

# BGM名称与其对应的音频位置
var _bgm_name_to_position: Dictionary[StringName, int] = {
	# 主菜单
	"crazy_dave": 0x98,
	# 选卡界面
	"choose_your_seeds": 0x7A,
	# 白天
	"grasswalk": 0x00,
	# 黑夜
	"moongrains": 0x30,
	# 泳池
	"watery_graves": 0x5E,
	# 迷雾
	"rigor_mormist": 0x7D,
	# 屋顶
	"graze_the_roof": 0xB8,
	# 小游戏
	"loonboon": 0xA6,
	# 解谜
	"cerebrawl": 0xB1,
	# 传送带
	"ultimate_battle": 0xD4,
	# 僵王
	"brainiac_maniac": 0x9E,
	# 禅境花园
	"zen_garden": 0xDD
}

## 确保曲目正在播放；同曲不重置播放进度。
func ensure_bgm(name: StringName) -> void:
	if _selected_bgm == name and _get_playback() != null:
		return
	select_bgm(name)


## 停止主旋律和夜晚鼓点，用于无背景音乐的演出或关卡。
func stop_bgm() -> void:
	_selected_bgm = &""
	Global.audio_manager.bgm_player.stop()
	stop_battle()


## 从指定 BGM 在模块音轨中的位置开始播放。
func select_bgm(name: StringName) -> void:
	if not _bgm_name_to_position.has(name):
		return
	# 选曲是明确的播放请求；停止后不能只依赖仍残留的current_bgm名称。
	if _get_playback() == null:
		Global.audio_manager.play_bgm(&"mainmusic")
	var current := _get_playback()
	if current == null:
		return
	_selected_bgm = name
	burst_state = BurstState.Off
	drums_state = DrumsState.Off
	burst_time_left = 0
	drums_time_left = 0
	queued_order = -1
	_main_volume = 1.0
	_drums_volume = 0.0
	_fade_volume = 0.0
	if is_instance_valid(_night_player):
		_night_player.stop()
	current.seek(_bgm_name_to_position[name], 0)
	if name == &"moongrains":
		_ensure_night_player()
		_night_player.stream_paused = Global.audio_manager.bgm_player.stream_paused
		_night_player.play()
		(_night_player.get_stream_playback() as AudioStreamPlaybackMPT).seek(0x5C, 0)
	_apply_mix()


## 保存当前模块音乐的逻辑曲目、序列位置和行位置。
##
## 模块音乐由序列和行共同确定播放进度；只保存普通音频的秒数无法稳定还原
## mainmusic.it 内部的曲目位置。
func save_playback_position() -> Dictionary:
	if _selected_bgm.is_empty():
		return {"bgm_name": &""}
	var current := _get_playback()
	if current == null:
		return {}
	return {
		"bgm_name": _selected_bgm,
		"order": current.get_current_order(),
		"row": current.get_current_row(),
		"burst_state": burst_state,
		"drums_state": drums_state,
		"burst_time_left": burst_time_left,
		"drums_time_left": drums_time_left,
		"queued_order": queued_order,
		"main_volume": _main_volume,
		"drums_volume": _drums_volume,
		"fade_volume": _fade_volume,
		"night_position": _night_position(),
	}


## 恢复模块音乐的逻辑曲目、序列位置和行位置。
func restore_playback_position(data: Dictionary) -> void:
	if data.is_empty():
		return
	var bgm_name := StringName(data.get("bgm_name", &""))
	if bgm_name.is_empty():
		stop_bgm()
		return
	if not _bgm_name_to_position.has(bgm_name):
		return
	if bgm_name != _selected_bgm or _get_playback() == null:
		select_bgm(bgm_name)
	var current := _get_playback()
	if current == null:
		return
	var order := int(data.get("order", -1))
	var row := int(data.get("row", -1))
	if order < 0 or row < 0:
		return
	current.seek(order, row)
	burst_state = int(data.get("burst_state", BurstState.Off)) as BurstState
	drums_state = int(data.get("drums_state", DrumsState.Off)) as DrumsState
	burst_time_left = float(data.get("burst_time_left", float(data.get("burst_counter", 0)) / 100.0))
	drums_time_left = float(data.get("drums_time_left", float(data.get("drums_counter", 0)) / 100.0))
	queued_order = int(data.get("queued_order", -1))
	_main_volume = float(data.get("main_volume", 1.0))
	_drums_volume = float(data.get("drums_volume", 0.0))
	_fade_volume = float(data.get("fade_volume", 0.0))
	var night: Dictionary = data.get("night_position", {})
	if _selected_bgm == &"moongrains" and not night.is_empty():
		_ensure_night_player()
		if not _night_player.playing:
			_night_player.play()
		(_night_player.get_stream_playback() as AudioStreamPlaybackMPT).seek(int(night.order), int(night.row))
	_apply_mix()

## 每帧推进，鼓组仍等待播放器的段落边界。
func update_battle(delta: float, zombie_count: int) -> void:
	if _get_playback() == null or not DYNAMIC_TUNES.has(_selected_bgm):
		return
	_update_arrangement(delta, zombie_count)
	_apply_mix()


## 大波来袭时提前增强编曲，不等待僵尸数量达到普通触发门槛。
func update_huge_wave_countdown(previous: float, remaining: float) -> void:
	var trigger := 7.0 if _selected_bgm == &"moongrains" else 4.0
	if previous > trigger and remaining <= trigger:
		start_burst()


func start_burst() -> void:
	if not DYNAMIC_TUNES.has(_selected_bgm) or _get_playback() == null:
		return
	if burst_state == BurstState.Off:
		burst_state = BurstState.Starting
		burst_time_left = 4.0


func set_paused(value: bool) -> void:
	if is_instance_valid(_night_player):
		_night_player.stream_paused = value


func _on_bgm_changed(name: StringName) -> void:
	if name != &"mainmusic":
		stop_battle()


func stop_battle() -> void:
	if is_instance_valid(_night_player):
		_night_player.stop()
	Global.audio_manager.bgm_player.volume_linear = 1.0


## 按曲名选择切换流程，夜晚的双播放头逻辑单独进入。
func _update_arrangement(delta: float, zombie_count: int) -> void:
	match _selected_bgm:
		&"grasswalk": _update_grasswalk(delta, zombie_count)
		&"moongrains": _update_moongrains(delta, zombie_count)
		&"watery_graves": _update_watery_graves(delta, zombie_count)
		&"rigor_mormist": _update_rigor_mormist(delta, zombie_count)
		&"graze_the_roof": _update_graze_the_roof(delta, zombie_count)


func _update_grasswalk(delta: float, zombie_count: int) -> void:
	_update_arrangement_step(delta, zombie_count, false)


func _update_watery_graves(delta: float, zombie_count: int) -> void:
	_update_arrangement_step(delta, zombie_count, false)


func _update_rigor_mormist(delta: float, zombie_count: int) -> void:
	_update_arrangement_step(delta, zombie_count, false)


func _update_graze_the_roof(delta: float, zombie_count: int) -> void:
	_update_arrangement_step(delta, zombie_count, false)


func _update_moongrains(delta: float, zombie_count: int) -> void:
	_update_arrangement_step(delta, zombie_count, true)


# 四首场地曲共用原版时序；夜晚使用独立增强段的时序。
func _update_arrangement_step(delta: float, zombie_count: int, night: bool) -> void:
	var current := _get_playback()
	if current == null:
		return
	var order := current.get_current_order()
	var previous_burst_time := burst_time_left
	burst_time_left = maxf(0.0, burst_time_left - delta)
	drums_time_left = maxf(0.0, drums_time_left - delta)
	_main_volume = 1.0
	_drums_volume = 0.0
	_fade_volume = 0.0
	match burst_state:
		BurstState.Off:
			if zombie_count >= 10:
				start_burst()
		BurstState.Starting:
			if night:
				if drums_state == DrumsState.Off:
					drums_state = DrumsState.OnQueued
					queued_order = order
					burst_time_left = 4.0
				elif drums_state == DrumsState.OnQueued:
					burst_time_left = 4.0
				else:
					_main_volume = clampf(burst_time_left / 4.0, 0.0, 1.0)
					if burst_time_left == 0:
						burst_state = BurstState.On
						burst_time_left = 8.0
			else:
				_fade_volume = 1.0 - burst_time_left / 4.0
				if previous_burst_time > 1.0 and burst_time_left <= 1.0:
					drums_state = DrumsState.OnQueued
					queued_order = order
				if burst_time_left == 0:
					burst_state = BurstState.On
					burst_time_left = 8.0
		BurstState.On:
			_fade_volume = 1.0
			if night:
				_main_volume = 0.0
			if burst_time_left == 0 and zombie_count < 4:
				burst_state = BurstState.Finishing
				burst_time_left = 11.0 if night else 8.0
				drums_state = DrumsState.Fading if night else DrumsState.OffQueued
				drums_time_left = 8.0 if night else 0
				queued_order = order
		BurstState.Finishing:
			if night:
				_main_volume = 1.0 - clampf(burst_time_left / 4.0, 0.0, 1.0)
			else:
				_fade_volume = burst_time_left / 8.0
			if burst_time_left == 0 and drums_state == DrumsState.Off:
				burst_state = BurstState.Off
	match drums_state:
		DrumsState.OnQueued:
			if order != queued_order:
				_drums_volume = 1.0
				drums_state = DrumsState.On
				if night and is_instance_valid(_night_player):
					(_night_player.get_stream_playback() as AudioStreamPlaybackMPT).seek(76 if order % 2 == 0 else 77, 0)
		DrumsState.On:
			_drums_volume = 1.0
		DrumsState.OffQueued:
			_drums_volume = 1.0
			if order != queued_order and not night:
				drums_state = DrumsState.Fading
				drums_time_left = 0.5
		DrumsState.Fading:
			_drums_volume = drums_time_left / (8.0 if night else 0.5)
			if drums_time_left == 0:
				drums_state = DrumsState.Off

	if burst_state == BurstState.Finishing and burst_time_left == 0.0 and drums_state == DrumsState.Off:
		burst_state = BurstState.Off


func _apply_mix() -> void:
	var current := _get_playback()
	if current == null:
		return
	Global.audio_manager.bgm_player.volume_linear = _main_volume if _selected_bgm == &"moongrains" else 1.0
	if is_instance_valid(_night_player):
		_night_player.volume_linear = _drums_volume if _selected_bgm == &"moongrains" else 0.0
	for channel in 30:
		current.set_channel_volume(channel, _channel_volume(channel))


## 每首曲目的频道分布独立列出，编号从零开始。
func _channel_volume(channel: int) -> float:
	match _selected_bgm:
		&"grasswalk": return _grasswalk_channel_volume(channel)
		&"watery_graves": return _watery_graves_channel_volume(channel)
		&"rigor_mormist": return _rigor_mormist_channel_volume(channel)
		&"graze_the_roof": return _graze_the_roof_channel_volume(channel)
		# 夜晚由两个播放头整段交叉渐变，不屏蔽模块频道。
		_: return 1.0


func _grasswalk_channel_volume(channel: int) -> float:
	if channel <= 23: return 1.0
	if channel >= 24 and channel <= 26: return _drums_volume
	if channel == 27: return _fade_volume
	return 0.0


func _watery_graves_channel_volume(channel: int) -> float:
	if channel <= 17: return 1.0
	# 18至24同时属于鼓组和增强组，原版取两组音量最大值。
	if channel >= 18 and channel <= 24: return maxf(_drums_volume, _fade_volume)
	if channel >= 25 and channel <= 28: return _drums_volume
	if channel == 29: return _fade_volume
	return 0.0


func _rigor_mormist_channel_volume(channel: int) -> float:
	if channel <= 15: return 1.0
	if channel >= 16 and channel <= 22: return _drums_volume
	if channel == 23: return _fade_volume
	return 0.0


func _graze_the_roof_channel_volume(channel: int) -> float:
	if channel <= 17: return 1.0
	if channel >= 18 and channel <= 20: return _drums_volume
	if channel == 21: return _fade_volume
	return 0.0


func _ensure_night_player() -> void:
	if is_instance_valid(_night_player):
		return
	_night_player = AudioStreamPlayer.new()
	_night_player.bus = &"BGM"
	# 同一模块的独立播放实例承载夜晚增强段，不移动主旋律的播放头。
	_night_player.stream = Global.audio_manager.get_bgm_stream(&"mainmusic")
	_night_player.volume_linear = 0.0
	Global.audio_manager.add_child(_night_player)


func _night_position() -> Dictionary:
	if not is_instance_valid(_night_player) or not _night_player.has_stream_playback():
		return {}
	var current := _night_player.get_stream_playback() as AudioStreamPlaybackMPT
	return {"order": current.get_current_order(), "row": current.get_current_row()}


func _get_playback() -> AudioStreamPlaybackMPT:
	var player := Global.audio_manager.bgm_player
	# 名称不代表播放头仍有效；暂停可保留播放头，stop或自然结束则没有。
	if Global.audio_manager.current_bgm == &"mainmusic" and is_instance_valid(player) and player.has_stream_playback():
		return player.get_stream_playback() as AudioStreamPlaybackMPT
	return null
