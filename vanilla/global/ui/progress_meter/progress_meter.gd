class_name ProgressMeter extends BasePanel
## 关卡进度条，同时作为boss血条

@export var progress_bar: TextureProgressBar

@export var flag_node: Control

@export var zombie_avatar: TextureRect

var wave_num: int

var flag_waves: Array[int]

## 从零开始的波次索引到复制旗帜节点的映射。
var flag_nodes: Dictionary[int, Control] = {}

var _zombie_avatar_start_offset: float

var _progress_bar_length: float
var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
var _display_progress := 0.0

const PROGRESS_RESPONSE := 8.0

func setup(data: Dictionary) -> void:
	wave_num = maxi(int(data.get("wave_num", 1)), 1)
	zombie_avatar.visible = data.get("show_zombie_avatar", true)
	flag_waves.clear()
	flag_nodes.clear()
	_zombie_avatar_start_offset = zombie_avatar.offset_left
	_progress_bar_length = _zombie_avatar_start_offset - flag_node.offset_left
	for flag_wave: int in data.get("flag_waves", []):
		if flag_wave < 0 or flag_wave >= wave_num:
			push_warning("ProgressMeter: flag wave %d is outside the zero-based range [0, %d]." % [flag_wave, wave_num - 1])
			continue
		if flag_nodes.has(flag_wave):
			continue
		flag_waves.append(flag_wave)
		var new_flag_node := flag_node.duplicate()
		progress_bar.add_child(new_flag_node)
		flag_nodes[flag_wave] = new_flag_node
		var flag_progress := clampf(float(flag_wave + 1) / wave_num, 0.0, 1.0)
		_set_horizontal_offset(new_flag_node, _zombie_avatar_start_offset - _progress_bar_length * flag_progress)
	flag_node.queue_free()
	_apply_display_progress()

func _process(delta: float) -> void:
	if _display_progress == progress:
		return
	_display_progress = lerpf(_display_progress, progress, 1.0 - exp(-PROGRESS_RESPONSE * delta))
	if absf(_display_progress - progress) < 0.0001:
		_display_progress = progress
	_apply_display_progress()

func _apply_display_progress() -> void:
	progress_bar.value = _display_progress
	# 右向左填充使用整张进度贴图的宽度，头像中心对齐填充前沿。
	var fill_edge := -progress_bar.texture_progress.get_width() * _display_progress
	var avatar_width := zombie_avatar.offset_right - zombie_avatar.offset_left
	_set_horizontal_offset(zombie_avatar, fill_edge - avatar_width * 0.5)

func _set_horizontal_offset(control: Control, left: float) -> void:
	var width := control.offset_right - control.offset_left
	control.offset_left = left
	control.offset_right = left + width

func raise_flag(flag_wave: int):
	var flag := flag_nodes.get(flag_wave) as Control
	if not flag:
		return
	var flag_top := flag.get_node_or_null("FlagTop") as Control
	if not flag_top:
		push_warning("ProgressMeter: duplicated flag has no FlagTop node.")
		return
	var tween := create_tween()
	tween.tween_property(flag_top, "position:y", -10.0, 0.5).as_relative()
