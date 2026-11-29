class_name Zombie extends Character
## 所有僵尸实体的公共基类
##
## 提供默认朝向、动画采样和水面裁剪等外观接口

## 普通水中裁剪的视觉校准线
@export var water_clip: Marker2D

## 黄油附着效果的挂点。
@export var butter_marker: Marker2D

## 是否处于尚未开始行动的等待状态。
@export var is_idle: bool = true

## 图鉴启动的动画状态路径，从 StateMachine 下的状态开始。
@export var almanac_animation_state := "Idle"

## 图鉴中是否使用场景自带的地面阴影。
@export var almanac_casts_shadow := true

## 本体及其身体碎片、灰烬替身共用的视觉比例
var visual_scale := 1.0

## 身体底部裁剪线的二维全局 Y（像素）
var bottom_clip := NAN

var _groan_time := -1.0
var _brains_variant := false
var _death_fall_played := false

func _init() -> void:
	_direction = LEFT
	reference_direction = LEFT

func setup_almanac_preview() -> void:
	is_idle = true
	var show_shadow := almanac_casts_shadow and shadow != null and shadow.visible and shadow.texture != null
	var state_path := almanac_animation_state.split("/")
	var preview_state := state_path[-1]
	var script := get_script() as Script
	while script != null:
		var states: Dictionary = script.get_script_constant_map().get("AnimationState", {})
		if states.has(preview_state) and "animation_state" in self:
			set("animation_state", states[preview_state])
			break
		script = script.get_base_script()
	super.setup_almanac_preview()
	if shadow:
		shadow.visible = show_shadow
	if animation_tree == null:
		return
	var blend_tree := animation_tree.tree_root as AnimationNodeBlendTree
	var branch := "StateMachine"
	var graph: AnimationNode
	if blend_tree != null and blend_tree.has_node(branch):
		graph = blend_tree.get_node(branch)
	for state in state_path:
		var machine := graph as AnimationNodeStateMachine
		if machine == null or not machine.has_node(state):
			animation_tree.active = false
			return
		var playback := animation_tree.get("parameters/%s/playback" % branch) as AnimationNodeStateMachinePlayback
		playback.start(state)
		animation_tree.advance(0.0)
		graph = machine.get_node(state)
		branch += "/" + state

func save() -> Dictionary:
	var data := super.save()
	data["is_idle"] = is_idle
	data["visual_scale"] = visual_scale
	data["groan_time"] = _groan_time
	data["brains_variant"] = _brains_variant
	data["death_fall_played"] = _death_fall_played
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	is_idle = data.get("is_idle", is_idle)
	visual_scale = maxf(float(data.get("visual_scale", visual_scale)), 0.01)
	_groan_time = float(data.get("groan_time", -1.0))
	_brains_variant = bool(data.get("brains_variant", false))
	_death_fall_played = bool(data.get("death_fall_played", false))

## 对应原版 UpdatePlaying 的叫声倒计时。抽签失败后本只僵尸不再重试。
func update_groan(delta: float, zombie_count: int) -> void:
	if _groan_time < 0.0:
		_groan_time = randf_range(3.0, 4.0)
		# 原版出场时有五分之一机会使用变体，部分类型初始化时强制关闭。
		_brains_variant = randi_range(0, 4) == 0 and entity_id not in [
			&"bungee_zombie", &"football_zombie", &"digger_zombie",
			&"pole_vaulting_zombie", &"dolphin_rider_zombie", &"zomboni",
			&"catapult_zombie", &"snorkel_zombie", &"bobsled_zombie",
			&"pogo_zombie", &"newspaper_zombie", &"balloon_zombie",
			&"dancing_zombie", &"backup_dancer",
		]
	if _groan_time == 0.0:
		return
	_groan_time = maxf(0.0, _groan_time - delta)
	if _groan_time > 0.0 or randi_range(1, zombie_count) != 1 or has_tag(&"headless") or entity_id == &"zomboss":
		return
	var sound: StringName = &"brains" if _brains_variant else &"groan"
	if entity_id == &"gargantuar":
		sound = &"low_groan"
	Global.audio_manager.play_sfx(sound)
	_groan_time = randi_range(500, 1499) / 100.0

## 由陆地死亡动画的方法轨道触发，进度定位和读档不重复播放。
func _on_death_fall() -> void:
	if not _can_play_death_fall():
		return
	_death_fall_played = true
	Global.audio_manager.play_sfx(&"zombie_falling")

func _can_play_death_fall() -> bool:
	if _death_fall_played or is_restoring or not placed or get_current_animation_info().delta <= 0.0:
		return false
	var board := context as Board
	var position_comp := Component.get_comp(self, Position3DComponent) as Position3DComponent
	return board != null and position_comp != null and not board.is_in_water(position_comp.position_3d)

## 默认的单层状态机动画信息。嵌套状态机由具体本体提供实际叶节点路径。
func get_current_animation_info() -> Dictionary:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var animation_name := String(playback.get_current_node())
	if animation_name in ["", "Start", "End"]:
		return {"anim_name": &"", "pos": 0.0, "delta": 0.0}
	return GroundTrackMotion.read_leaf(animation_tree, "StateMachine/%s/%s" % [animation_name, animation_name])

## 返回本帧目标动画的根位移。组件明确列出可驱动移动的动画，攻击／跳跃不会混入。
## [param ground_node] 由具有根位移的具体本体提供，不要求所有僵尸都有地面锚点。
## [param local_space] 用于舞步等自行处理逻辑方向的移动；默认换算为全局二维横向位移。
func sample_ground_motion(animations: Array[StringName], ground_node: Node2D, local_space := false) -> float:
	if not animation_tree.active:
		return 0.0
	var animation_info := get_current_animation_info()
	if animation_info.anim_name not in animations:
		return 0.0
	var animation := animation_player.get_animation(animation_info.anim_name)
	var track_path := NodePath("Body/BodyCorrect/_ground:position")
	var track_index := animation.find_track(track_path, Animation.TYPE_VALUE)
	assert(track_index >= 0, "移动动画缺少根位移轨道：%s" % animation_info.anim_name)
	var ground_motion := GroundTrackMotion.sample(animation, track_index, animation_info.pos, animation_info.delta)
	if not local_space:
		ground_motion *= (ground_node.get_parent() as Node2D).global_transform.x.x
	return ground_motion

## clip_y 为调用方已计算好的裁剪线二维全局 Y（像素）；NAN 表示离水。
## 本体直接应用裁剪与阴影显隐，不判断地形或移动阶段。
func set_water_visual(clip_y: float) -> void:
	bottom_clip = clip_y
	if is_nan(clip_y):
		body.clear_bottom_clip()
	else:
		body.set_bottom_clip(clip_y)
	if shadow:
		shadow.visible = is_nan(clip_y)

## 跳跃、飞行等特殊阶段自行管理阴影，只清除水面裁剪及其刷新状态。
func clear_water_clip() -> void:
	bottom_clip = NAN
	body.clear_bottom_clip()

## 返回 water_clip 相对本体原点的二维全局纵向偏移（像素）
func get_water_clip_offset_y() -> float:
	return water_clip.global_position.y - global_position.y if water_clip else 0.0

## 返回灰烬替身应继承的视觉比例
func get_charred_visual_scale() -> float:
	return visual_scale
