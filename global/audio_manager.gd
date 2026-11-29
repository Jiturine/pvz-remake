class_name AudioManager extends Node
## 音频管理器

## bgm更换时触发
signal bgm_changed(bgm_name: StringName)

class SfxDefinition extends RefCounted:
	var streams: Array[AudioStream] = []
	var pitch_range_semitones := 0.0
	var minimum_interval := 0.0
	var last_started_usec := -1

## BGM播放器
var bgm_player: AudioStreamPlayer

## 已注册的bgm资源
var bgm_registry: Dictionary[StringName, AudioStream]

## 当前播放的BGM名称
var current_bgm: StringName = &""

## 已注册的音效资源
var sfx_registry: Dictionary[StringName, SfxDefinition]

var _sfx_players: Dictionary[StringName, AudioStreamPlayer]
var _sfx_bindings: Dictionary[int, Array] = {}
var _bound_players: Dictionary[StringName, AudioStreamPlayer] = {}
var _bound_active: Dictionary[StringName, bool] = {}

func _init() -> void:
	# 音频服务不随战场停止；关卡显式控制背景音乐的暂停，菜单和演出音效仍可播放。
	process_mode = Node.PROCESS_MODE_ALWAYS

## 注册背景音乐
func register_bgm(bgm_name: StringName, audio_stream: AudioStream) -> void:
	bgm_registry[bgm_name] = audio_stream

## 获取已注册的背景音乐，供多声部音乐播放器共享资源。
func get_bgm_stream(bgm_name: StringName) -> AudioStream:
	return bgm_registry.get(bgm_name) as AudioStream

## 注册音效，[pitch_range_semitones] 是每次播放时的随机半音范围
## 正范围从 0 向上随机，负范围从该值向 0 随机。
## minimum_interval 限制同类音效的最短播放间隔，默认允许连续播放。
func register_sfx(
	sfx_name: StringName,
	audio_streams: Array,
	pitch_range_semitones := 0.0,
	minimum_interval := 0.0,
) -> void:
	var definition := SfxDefinition.new()
	for stream in audio_streams:
		if stream is AudioStream:
			definition.streams.append(stream)
	if definition.streams.is_empty():
		push_error("音效 '%s' 至少要有 1 个 AudioStream" % sfx_name)
		return
	definition.pitch_range_semitones = pitch_range_semitones
	definition.minimum_interval = maxf(minimum_interval, 0.0)
	sfx_registry[sfx_name] = definition

	var player := _sfx_players.get(sfx_name) as AudioStreamPlayer
	if player:
		_sfx_players.erase(sfx_name)
		player.queue_free()


## 播放音效，返回该声音在复音播放器中的 ID；播放失败时返回 -1。
func play_sfx(sfx_name: StringName, pitch_semitones := 0.0) -> int:
	var definition := sfx_registry.get(sfx_name) as SfxDefinition
	if definition == null: return -1
	var now := Time.get_ticks_usec()
	if definition.last_started_usec >= 0 and now - definition.last_started_usec < definition.minimum_interval * 1000000.0:
		return -1

	var playback := _get_sfx_playback(sfx_name)
	if playback == null: return -1

	var pitch_steps := randf_range(
		minf(0.0, definition.pitch_range_semitones),
		maxf(0.0, definition.pitch_range_semitones),
	)
	var pitch_scale := pow(2.0, (pitch_steps + pitch_semitones) / 12.0)
	var playback_id := playback.play_stream(
		definition.streams.pick_random(),
		0.0, 0.0,
		pitch_scale,
		AudioServer.PLAYBACK_TYPE_DEFAULT,
		&"SFX",
	)
	if playback_id >= 0:
		definition.last_started_usec = Time.get_ticks_usec()
	return playback_id

## 绑定持续声音的有效条件；同类声音共用一个播放器，最后一个宿主结束时停止。
## 条件只描述玩法状态；场景暂停由宿主的 can_process() 自动控制。
func bind_sfx(owner_node: Node, sfx_name: StringName, active: Callable, looped := true) -> void:
	var owner_id := owner_node.get_instance_id()
	if not _sfx_bindings.has(owner_id):
		_sfx_bindings[owner_id] = []
		owner_node.tree_exiting.connect(_unbind_sfx.bind(owner_id), CONNECT_ONE_SHOT)
	_sfx_bindings[owner_id].append({"owner": weakref(owner_node), "name": sfx_name, "active": active, "looped": looped})

func _unbind_sfx(owner_id: int) -> void:
	_sfx_bindings.erase(owner_id)
	_update_bound_sfx()

## 有限长的共用歌曲结束后，允许下一次语义事件重新播放。
func replay_bound_sfx(sfx_name: StringName) -> void:
	var player := _bound_players.get(sfx_name) as AudioStreamPlayer
	if player and not player.playing:
		player.play()

func _process(_delta: float) -> void:
	_update_bound_sfx()

func _update_bound_sfx() -> void:
	var requested: Dictionary = {}
	for bindings in _sfx_bindings.values():
		for binding: Dictionary in bindings:
			var owner_node := binding.owner.get_ref() as Node
			if owner_node == null or owner_node.is_queued_for_deletion() or not binding.active.call():
				continue
			var name: StringName = binding.name
			if not requested.has(name):
				requested[name] = {"audible": false, "looped": binding.looped}
			requested[name].audible = requested[name].audible or owner_node.can_process()
	for name: StringName in _bound_active.keys():
		if not requested.has(name):
			_bound_active.erase(name)
			if _bound_players.has(name):
				_bound_players[name].queue_free()
				_bound_players.erase(name)
	for name: StringName in requested:
		var player := _bound_players.get(name) as AudioStreamPlayer
		if not _bound_active.has(name) and requested[name].audible:
			var definition := sfx_registry.get(name) as SfxDefinition
			if definition == null:
				continue
			player = AudioStreamPlayer.new()
			player.stream = definition.streams.pick_random().duplicate()
			if player.stream is AudioStreamOggVorbis:
				(player.stream as AudioStreamOggVorbis).loop = requested[name].looped
			player.bus = &"SFX"
			add_child(player)
			player.play()
			_bound_players[name] = player
			_bound_active[name] = true
		if player:
			player.stream_paused = not requested[name].audible

## 停止指定音效的一个播放实例。
func stop_sfx(sfx_name: StringName, playback_id: int) -> void:
	var player := _sfx_players.get(sfx_name) as AudioStreamPlayer
	if player == null or playback_id < 0:
		return
	var playback := player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback:
		playback.stop_stream(playback_id)


## 播放背景音乐
func play_bgm(bgm_name: StringName) -> void:
	if not bgm_registry.has(bgm_name):
		return
	bgm_player.stream = bgm_registry[bgm_name]
	bgm_player.play()
	current_bgm = bgm_name
	bgm_player.volume_linear = 1.0
	bgm_changed.emit(bgm_name)


func _ready() -> void:
	_ensure_bus("BGM")
	_ensure_bus("SFX")
	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = "BGM"
	add_child(bgm_player)


func _get_sfx_playback(sfx_name: StringName) -> AudioStreamPlaybackPolyphonic:
	var player := _sfx_players.get(sfx_name) as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		var polyphonic_stream := AudioStreamPolyphonic.new()
		# 每种音效最多同时播放 8 个实例。
		polyphonic_stream.polyphony = 8
		player.stream = polyphonic_stream
		player.bus = &"SFX"
		add_child(player)
		player.play()
		_sfx_players[sfx_name] = player
	return player.get_stream_playback() as AudioStreamPlaybackPolyphonic

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
