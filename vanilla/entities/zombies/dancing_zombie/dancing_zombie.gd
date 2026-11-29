class_name DancingZombie extends Zombie
## 舞王僵尸

## 死亡动画结束事件。
signal death_animation_end

## 啃咬伤害方法轨道事件。
signal eat_animation_trigger

## 碾压动画结束事件。
signal mowed_animation_end

## 指向召唤动画结束事件。
signal point_animation_finished

## 收到开始啃咬请求。
signal attack_requested

## 收到恢复行走请求。
signal walk_requested

enum AnimationState {
	Moonwalk,
	Point,
	Walk,
	ArmRaise,
	Eat,
	Death,
	Mowed,
	Idle,
}

# 抬臂动画从第 0.5 秒开始，衔接共享舞步的第 12 帧。
const ARM_RAISE_SEEK := 0.6 * 0.833333

var spotlight_colors := [
	Color.from_rgba8(250, 250, 160),
	Color.from_rgba8(114, 234, 170),
	Color.from_rgba8(216, 126, 202),
	Color.from_rgba8(90, 110, 140),
	Color.from_rgba8(240, 90, 130)
]

## 当前主动画状态。
@export var animation_state := AnimationState.Idle

## 当前是否显示啃咬动画。
var is_attacking := false

## 当前是否显示碾压动画。
var is_mowed := false

## 当前是否显示恶心表情。
var grossout_face := false

## 头部外观根节点。
@export var head_group: Node2D

## 头部主贴图节点。
@export var head_sprite: Sprite2D

## 恶心表情时整体隐藏的嘴部，内部动画仍由原轨道控制。
@export var face_node: CanvasItem
@export var grossout_head_texture: Texture2D
@export var normal_head_texture: Texture2D

## 外侧手臂外观根节点。
@export var outer_arm_group: Node2D

## 外侧上臂贴图节点。
@export var outer_arm_upper_sprite: Sprite2D

## 外侧下臂贴图节点。
@export var outer_arm_lower_sprite: Sprite2D

## 动画根位移节点。
@export var ground_node: Node2D

## 啃咬粒子生成点。
@export var bite_particle_marker: Marker2D

## 对应居中碎片的生成位置与朝向，随本体动画移动。
@export var head_drop_marker: Marker2D

@export var arm_drop_marker: Marker2D

## 断臂后的上臂贴图。
@export var outer_arm_upper_texture_with_bone: Texture2D

## 随本体创建的聚光灯场景。
@export var spotlight_scene: PackedScene

var _spotlight: DancerSpotlight
var _spotlight_age := 0.0
var _spotlight_visible := false
var _dance_mirrored := false

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	_spotlight = spotlight_scene.instantiate() as DancerSpotlight
	add_child(_spotlight)
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_spotlight.visible = _spotlight_visible
	_update_spotlight_color()
	_apply_death_time_scale()

func _process(delta: float) -> void:
	_spotlight_age += delta
	_update_spotlight_color()

## 保存舞王的外观与动画状态。
func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["spotlight_age"] = _spotlight_age
	data["full_animation_state"] = playback.get_current_node()
	data["anim_position"] = playback.get_current_play_position()
	data["dance_mirrored"] = _dance_mirrored
	data["spotlight_visible"] = _spotlight_visible
	return data

## 恢复舞王的外观与动画状态。
func restore(data: Dictionary) -> void:
	super.restore(data)
	death_time_scale = data["death_time_scale"]
	_apply_death_time_scale()
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", false)
	is_mowed = data.get("is_mowed", false)
	_spotlight_age = data.get("spotlight_age", 0.0)
	set_dance_mirrored(data["dance_mirrored"])
	var full_animation_state: StringName = data.get("full_animation_state", &"Walk")
	var animation_position: float = data.get("anim_position", 0.0)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(full_animation_state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % full_animation_state, animation_position)
	set_spotlight_visible(data["spotlight_visible"])

## 原版舞王灰烬不继承小僵尸比例。
func get_charred_visual_scale() -> float:
	return 1.0

## 隐藏外侧手臂并替换断臂贴图。
func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
	outer_arm_group.hide()

## 隐藏头部。
func hide_head() -> void:
	head_group.hide()

## 替换头部贴图并隐藏嘴部，不改变头部位置或动画。
func set_grossout_face(enabled: bool) -> void:
	grossout_face = enabled
	head_sprite.texture = grossout_head_texture if grossout_face else normal_head_texture
	face_node.visible = not grossout_face

func start_attack() -> void:
	attack_requested.emit()

func start_walk() -> void:
	walk_requested.emit()

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

func start_mowed() -> void:
	is_attacking = false
	is_mowed = true
	animation_state = AnimationState.Mowed

## 显示月球漫步动画。
func show_moonwalk() -> void:
	animation_state = AnimationState.Moonwalk

## 开场预览以资源原速播放月球漫步，实战入场仍使用场景配置的两倍速。
func show_street_preview() -> void:
	show_moonwalk()
	animation_tree.set("parameters/StateMachine/Moonwalk/TimeScale/scale", 1.0)

## 显示指向动画。
func show_point() -> void:
	animation_state = AnimationState.Point

## 显示啃咬动画。
func show_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

## 显示行走动画。
func show_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

## 显示抬臂动画；进入指定舞步时可从衔接位置开始。
func show_arm_raise(seek_to_start := false) -> void:
	if animation_state == AnimationState.ArmRaise:
		return
	animation_state = AnimationState.ArmRaise
	if seek_to_start:
		animation_tree.set("parameters/StateMachine/ArmRaise/TimeSeek/seek_request", ARM_RAISE_SEEK)

## 设置舞步的额外视觉镜像，不改变逻辑朝向。
func set_dance_mirrored(value: bool) -> void:
	if value == _dance_mirrored:
		return
	_dance_mirrored = value
	if body:
		var mirror_sign := -1.0 if value else 1.0
		body.scale.x = absf(body.scale.x) * get_mirror_sign() * mirror_sign

## 设置聚光灯显隐
func set_spotlight_visible(value: bool) -> void:
	_spotlight_visible = value
	if is_instance_valid(_spotlight):
		_spotlight.visible = value

func _update_spotlight_color() -> void:
	if not is_instance_valid(_spotlight):
		return
	var color_index := int(_spotlight_age) * 7 % spotlight_colors.size() if _spotlight_age >= 7.0 else 0
	_spotlight.set_light_color(spotlight_colors[color_index])

func _on_point_animation_end() -> void:
	point_animation_finished.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()
