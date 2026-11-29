class_name CreditsReanimation extends Node2D
## MV专用视觉片段：按统一时间采样转换资源，并恢复原版附属动画和文字指令。
## 不创建战场组件，不执行导入动画中的玩法方法轨道。

## 已转换场景的动画播放器，直接打开片段场景时也可配置此引用。
@export var animation_player: AnimationPlayer
## 当前片段在编排数据中的原版资源名。
var asset_id := ""
# 该片段的原始帧率、动作层与附属指令。
var _definition: Dictionary
var _manifest: Dictionary
var _art: Node2D
var _animation: StringName
var _frame_count := 1
var _frame_start := 0
var _import_fps := 12.0
# 完整动画资源中的动作起点；已经切片的资源从0开始。
var _animation_frame_start := 0
var _children: Dictionary = {}
var _labels: Dictionary = {}
var _node_map: Dictionary = {}
var _attachment_keys: Dictionary[String, Array] = {}
# 眨眼只采样眼睛轨道，避免覆盖唱歌和身体动作。
var _blink_player: AnimationPlayer
# 普通射手把头部idle拆成独立动画，MV需要与身体同时采样。
var _head_player: AnimationPlayer
# 播放期间保留场景，避免转场时重复解析资源；退出MV即释放。
static var _scene_cache: Dictionary = {}
# 按场景和动作共享只读视觉库，仅无效贴图键需要动画副本。
static var _library_cache: Dictionary = {}


## 在歌曲开始前保留演员资源，避免转场当帧同步重新加载场景。
static func prepare_resources(manifest: Dictionary) -> void:
	for definition: Dictionary in manifest.assets.values():
		if definition.get("missing", false): continue
		var path := String(definition.scene)
		if not _scene_cache.has(path): _scene_cache[path] = load(path) as PackedScene


## 退出MV时释放本次播放共享的场景和只读视觉动画副本。
static func release_resources() -> void:
	_library_cache.clear()
	_scene_cache.clear()


## 从转换场景建立纯视觉实例，保留原节点顺序和动画路径。
func configure(id: String, manifest: Dictionary, layer := "") -> void:
	asset_id = id
	_manifest = manifest
	_definition = manifest.assets[id]
	var path := String(_definition.scene)
	if not _scene_cache.has(path): _scene_cache[path] = load(path) as PackedScene
	_art = (_scene_cache[path] as PackedScene).instantiate() as Node2D
	_prepare_entity_visual()
	_strip_gameplay(_art)
	add_child(_art)
	var players := _art.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		# 静态Army编队没有播放器；其附属僵尸仍由原版指令独立播放。
		animation_player = AnimationPlayer.new()
		_art.add_child(animation_player)
		var library := AnimationLibrary.new()
		var pose := Animation.new()
		pose.length = maxf((float(_definition.frames) - 1.0) / float(_definition.fps), 0.001)
		library.add_animation(&"Pose", pose)
		animation_player.add_animation_library(&"", library)
	else:
		animation_player = players[0] as AnimationPlayer
	for node in _art.find_children("*", "Node2D", true, false):
		_node_map[String(node.name)] = node
	_animation = _find_animation(layer)
	_sanitize_textures()
	var animation := animation_player.get_animation(_animation)
	_frame_count = int(_definition.layers.get(layer, [0, _definition.frames])[1])
	_frame_start = int(_definition.layers.get(layer, [0, _definition.frames])[0])
	_prepare_attachment_keys()
	var full_animation := _animation == &"ALL_ANIMS"
	_animation_frame_start = _frame_start if full_animation else 0
	var imported_frames := int(_definition.frames) if full_animation else _frame_count
	_import_fps = float(imported_frames - 1) / animation.length if animation.length > 0.0 else float(_definition.fps)
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation_player.play(_animation)
	_prepare_head_idle(layer)


func _prepare_entity_visual() -> void:
	if not String(_definition.scene).begins_with("res://vanilla/entities/"): return
	var body := _art.get("body") as Node2D
	var shadow := _art.get("shadow") as Sprite2D
	if body == null or shadow == null: return
	var correction := body.get_node_or_null("BodyCorrect") as Node2D
	if correction != null:
		# 战场影子位于脚底原点；恢复reanim原点时与身体一起平移。
		shadow.position += body.transform.basis_xform(-correction.position)


func _sanitize_textures() -> void:
	var cache_key := String(_definition.scene) + "::" + String(_animation)
	if _library_cache.has(cache_key):
		var libraries: Dictionary = _library_cache[cache_key]
		for name: StringName in libraries:
			animation_player.remove_animation_library(name)
			animation_player.add_animation_library(name, libraries[name])
		return
	var libraries: Dictionary = {}
	# 只检查实际会采样的动作；未使用的死亡/射击等资源无需逐实例深复制。
	for library_name in animation_player.get_animation_library_list():
		var library := animation_player.get_animation_library(library_name)
		var replacement: AnimationLibrary
		for name in library.get_animation_list():
			var qualified := String(name) if library_name == &"" else String(library_name) + "/" + String(name)
			if qualified != String(_animation) and not String(name).to_lower().ends_with("blink") and not String(name).to_lower().ends_with("head_idle"): continue
			var animation := library.get_animation(name)
			var invalid: Array[Vector2i] = []
			for track in animation.get_track_count():
				if animation.track_get_type(track) != Animation.TYPE_VALUE or not String(animation.track_get_path(track)).ends_with(":texture"): continue
				for key in animation.track_get_key_count(track):
					var value: Variant = animation.track_get_key_value(track, key)
					if value != null and not value is Texture2D: invalid.append(Vector2i(track, key))
			if invalid.is_empty(): continue
			# 保留共享贴图，只复制确实要修改的Animation，不修改导入资源。
			if replacement == null: replacement = library.duplicate(false) as AnimationLibrary
			var cleaned := animation.duplicate(false) as Animation
			for key in invalid: cleaned.track_set_key_value(key.x, key.y, null)
			replacement.remove_animation(name)
			replacement.add_animation(name, cleaned)
		if replacement != null:
			animation_player.remove_animation_library(library_name)
			animation_player.add_animation_library(library_name, replacement)
		libraries[library_name] = animation_player.get_animation_library(library_name)
	_library_cache[cache_key] = libraries


func _strip_gameplay(node: Node) -> void:
	# 只在MV私有实例上移除宿主脚本；不修改原场景资源或实体注册。
	if node is AnimationTree:
		(node as AnimationTree).active = false
	node.set_script(null)
	if node is Node2D and node.name == &"BodyCorrect":
		(node as Node2D).position = Vector2.ZERO
	for child in node.get_children():
		_strip_gameplay(child)


func _find_animation(layer: String) -> StringName:
	var candidates := animation_player.get_animation_list()
	var wanted := layer.trim_prefix("anim_").trim_prefix("full_").to_lower().replace("_", "")
	# 优先匹配动作本身和资源原名，不能把idle误选为head_idle或blink。
	for name in candidates:
		var normalized := String(name).to_lower().replace("_", "")
		var resource_name := animation_player.get_animation(name).resource_name.to_lower().replace("_", "")
		if not wanted.is_empty() and (normalized == wanted or resource_name == asset_id + wanted): return name
	for name in candidates:
		var normalized := String(name).to_lower().replace("_", "")
		var resource_name := animation_player.get_animation(name).resource_name.to_lower().replace("_", "")
		if not wanted.is_empty() and not normalized.ends_with("head" + wanted) and (normalized.ends_with(wanted) or resource_name.ends_with(wanted)):
			return name
	for name in candidates:
		if name != &"RESET": return name
	assert(false, "MV片段没有可播放动画：%s" % asset_id)
	return &""


func _prepare_head_idle(layer: String) -> void:
	if not layer.ends_with("idle"): return
	for name in animation_player.get_animation_list():
		if not String(name).to_lower().replace("_", "").ends_with("headidle"): continue
		var library := AnimationLibrary.new()
		library.add_animation(&"HeadIdle", animation_player.get_animation(name))
		_head_player = AnimationPlayer.new()
		animation_player.get_parent().add_child(_head_player)
		_head_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_head_player.add_animation_library(&"", library)
		_head_player.play(&"HeadIdle")
		return


## elapsed为局部秒数；普通附件循环按原版N帧周期采样N-1帧的动作跨度。
## full_last用于MV主片段的完整末帧模式；附件hold标签使用普通末帧模式。
func sample(elapsed: float, rate: float, hold := false, full_last := false) -> void:
	var frames := maxf(float(_frame_count), 1.0)
	var frame := elapsed * rate
	if full_last:
		frame = minf(frame, frames - 1.0) if hold else minf(fposmod(frame, frames), frames - 1.0)
	else:
		# Reanimator::Update以N归一化时间，GetFrameTime再乘N-1。
		# 直接对N帧取模会在末尾额外停住一帧，然后突然重置动作。
		var phase := clampf(frame / frames, 0.0, 1.0) if hold else fposmod(frame / frames, 1.0)
		frame = phase * (frames - 1.0)
	# update_only跳过方法和音频轨道，所有时间只由MV主时钟控制。
	animation_player.seek((frame + _animation_frame_start) / maxf(_import_fps, 0.001), true, true)
	if _head_player != null:
		var phase := frame / maxf(float(_frame_count - 1), 1.0)
		_head_player.seek(phase * _head_player.get_animation(&"HeadIdle").length, true, true)
	var track_frame := frame + _frame_start
	for track: Dictionary in _definition.tracks:
		var anchor := get_anchor(track.node)
		if anchor == null: continue
		var keys: Array = track.keys
		var key_index := 0
		for index in range(1, keys.size()):
			if keys[index][0] > track_frame: break
			key_index = index
		if track.attachment:
			_sample_attachment(track.node, anchor, _attachment_keys[track.node][key_index], track_frame, elapsed, rate, hold, full_last)
		else:
			_sample_text(track.node, anchor, keys[key_index])


## 同一连续可见区间的关键帧共享一份已解析的附件指令。
func _prepare_attachment_keys() -> void:
	_attachment_keys.clear()
	for track: Dictionary in _definition.tracks:
		if not track.attachment:
			continue
		var entries: Array[Dictionary] = []
		var previous_command := ""
		var instruction: Dictionary = {}
		for key: Array in track.keys:
			var command := String(key[3]) if float(key[1]) >= 0.0 else ""
			if command != previous_command:
				instruction = _parse_attachment(track, command, int(key[0]))
				previous_command = command
			entries.append(instruction)
		_attachment_keys[track.node] = entries


func _parse_attachment(track: Dictionary, command: String, start_frame: int) -> Dictionary:
	if not command.begins_with("attacher__"):
		return {}
	var tags := command.split("[")
	var parts := tags[0].trim_prefix("attacher__").split("__")
	var id := String(parts[0]).to_lower().replace("_", "")
	if not _manifest.assets.has(id) or _manifest.assets[id].get("missing", false):
		return {}
	var child_rate := 12.0
	for tag in tags:
		var value := tag.trim_suffix("]")
		if value.is_valid_float():
			child_rate = value.to_float()
	return {
		"id": id,
		"layer": parts[1] if parts.size() > 1 else "",
		"start": start_frame,
		"continuous": _attachment_spans_loop(track, command),
		"rate": child_rate,
		"hold": command.contains("[hold]"),
		"once": command.contains("[once]"),
	}


func _sample_attachment(node_name: String, anchor: Node2D, instruction: Dictionary, frame: float, elapsed: float, rate: float, hold: bool, full_last: bool) -> void:
	var state: Dictionary = _children.get(node_name, {})
	if instruction.is_empty():
		if not state.is_empty():
			(state.clip as Node).free()
			_children.erase(node_name)
		return
	if state.is_empty() or state.instruction.start != instruction.start:
		if not state.is_empty(): (state.clip as Node).free()
		var clip := CreditsReanimation.new()
		anchor.add_child(clip)
		clip.configure(instruction.id, _manifest, instruction.layer)
		state = {"clip": clip, "instruction": instruction}
		_children[node_name] = state
	# 自身alpha轨道不传播给Sprite子节点，附件颜色必须显式传递。
	anchor.visible = true
	var child := state.clip as CreditsReanimation
	child.show()
	child.modulate = (anchor as Sprite2D).self_modulate if anchor is Sprite2D else Color.WHITE
	var child_rate: float = instruction.rate
	# 姿态帧会随父片段循环归零，附件的独立播放时间不能跟着归零。
	# 全周期保持同一指令的静态编队持续播放；有隐藏/换动作的区间按本轮起点计时。
	var clock := elapsed
	if not hold and not instruction.continuous and rate > 0.0:
		clock = fposmod(elapsed, float(_frame_count) / rate)
	var origin := maxf(float(instruction.start - _frame_start), 0.0)
	if not full_last and _frame_count > 1:
		origin *= float(_frame_count) / float(_frame_count - 1)
	var seconds := clock - origin / maxf(rate, 0.001)
	# 原版最后的向日葵和舞台在第255帧定格，歌曲和其余演员继续播放。
	if asset_id == "creditsmain3" and instruction.id in ["sunflower", "creditsstage"] and frame > 255.0:
		seconds = (255.0 - float(instruction.start)) / maxf(rate, 0.001)
	child.sample(maxf(seconds, 0.0), child_rate, instruction.hold)
	if instruction.once and seconds * child_rate >= child._frame_count: child.hide()
	if instruction.id == "zombiecreditsdance":
		var tongue := child.get_anchor("Anim_tongue")
		if tongue: tongue.visible = anchor.get_index() % 4 == 1 and tongue.visible


# 整个父动作内始终可见且指令一致，意味着附件不因父动画循环而重新开始。
func _attachment_spans_loop(track: Dictionary, command: String) -> bool:
	var first: Array = track.keys[0]
	for key: Array in track.keys:
		if key[0] <= _frame_start:
			first = key
		elif key[0] < _frame_start + _frame_count:
			if float(key[1]) < 0.0 or String(key[3]) != command: return false
	return float(first[1]) >= 0.0 and String(first[3]) == command


func _sample_text(node_name: String, anchor: Node2D, key: Array) -> void:
	var label := _labels.get(node_name) as CreditsText
	if label == null:
		label = CreditsText.new()
		anchor.add_child(label)
		_labels[node_name] = label
	label.visible = float(key[1]) >= 0.0 and not String(key[3]).is_empty()
	if label.visible: anchor.visible = true
	label.modulate = Color(1, 1, 1, float(key[2]))
	var black := asset_id == "creditswearetheundead" or (asset_id in ["creditsmain2", "creditsmain3"] and animation_player.current_animation_position * _import_fps < 124.0)
	label.configure(String(key[3]), black)


## 返回包含附属片段在内的全部视觉片段，用于嘴形与眨眼等MV覆盖。
func get_clips() -> Array[CreditsReanimation]:
	var result: Array[CreditsReanimation] = [self]
	for state: Dictionary in _children.values():
		result.append_array((state.clip as CreditsReanimation).get_clips())
	return result


func get_anchor(track_name: String) -> Node2D:
	return _node_map.get(track_name) as Node2D


## 对应原版主片段的绘制分组，只设置实例层级。
func assign_stage_layers() -> void:
	for node in _art.get_children():
		if not node is CanvasItem: continue
		var name_lower := String(node.name).to_lower()
		var layer := 0
		if name_lower.begins_with("background"): layer = -10
		elif name_lower.begins_with("attacher__zombie") or name_lower.begins_with("attacher__undead") or name_lower.begins_with("attacher__discolights"): layer = 10
		elif name_lower.begins_with("words") or name_lower.begins_with("spotfront") or name_lower.begins_with("attacher__cattail"): layer = 20
		(node as CanvasItem).z_index = layer


## 只覆写MV实例中的贴图，不修改导入资源和原实体场景。
func override_texture(node_name: String, texture: Texture2D) -> void:
	var sprite := _node_map.get(node_name) as Sprite2D
	if sprite: sprite.texture = texture


## 对已有向日葵叠加一次眨眼；负时间表示隐藏眨眼贴图。
func sample_blink(seconds: float) -> void:
	var sprite := _node_map.get("Anim_blink") as Sprite2D
	if sprite == null: return
	sprite.hide()
	if seconds < 0.0: return
	if _blink_player == null:
		var source := animation_player.get_animation(_find_animation("anim_blink"))
		var animation := source.duplicate(true) as Animation
		for track in range(animation.get_track_count() - 1, -1, -1):
			if not String(animation.track_get_path(track)).contains("Anim_blink:"):
				animation.remove_track(track)
		var library := AnimationLibrary.new()
		library.add_animation(&"Blink", animation)
		_blink_player = AnimationPlayer.new()
		_art.add_child(_blink_player)
		_blink_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_blink_player.add_animation_library(&"", library)
		_blink_player.play(&"Blink")
	# 转换资源按12fps保存，原版MV眨眼使用15fps。
	var position := seconds * 15.0 / 12.0
	if position <= _blink_player.get_animation(&"Blink").length:
		_blink_player.seek(position, true, true)
