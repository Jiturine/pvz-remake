class_name BackupDancer extends Zombie
## 伴舞僵尸

## 死亡动画结束事件。
signal death_animation_end

## 啃咬伤害方法轨道事件。
signal eat_animation_trigger

## 碾压动画结束事件。
signal mowed_animation_end

## 开始或停止啃咬时通知舞团组件。
signal attack_state_changed(attacking: bool)

enum AnimationState {
	Walk,
	ArmRaise,
	Eat,
	Death,
	Mowed,
	Idle,
}

# 抬臂动画从第 0.5 秒开始，衔接共享舞步的第 12 帧。
const ARM_RAISE_SEEK := 0.6 * 0.833333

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

var _dance_frame := -1
var _arm_hidden := false
var _head_hidden := false
var _dance_mirrored := false

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_apply_death_time_scale()

## 保存伴舞的外观与动画状态。
func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["dance_frame"] = _dance_frame
	data["arm_hidden"] = _arm_hidden
	data["head_hidden"] = _head_hidden
	data["full_animation_state"] = playback.get_current_node()
	data["anim_position"] = playback.get_current_play_position()
	data["dance_mirrored"] = _dance_mirrored
	return data

## 恢复伴舞的外观与动画状态。
func restore(data: Dictionary) -> void:
	super.restore(data)
	death_time_scale = data["death_time_scale"]
	_apply_death_time_scale()
	animation_state = data.get("animation_state", animation_state)
	_dance_frame = data.get("dance_frame", -1)
	is_attacking = data.get("is_attacking", false)
	is_mowed = data.get("is_mowed", false)
	_arm_hidden = data.get("arm_hidden", false)
	_head_hidden = data.get("head_hidden", false)
	_set_dance_mirrored(data["dance_mirrored"])
	var full_animation_state: StringName = data.get("full_animation_state", &"Walk")
	var animation_position: float = data.get("anim_position", 0.0)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(full_animation_state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % full_animation_state, animation_position)
	if _arm_hidden: hide_outer_arm()
	if _head_hidden: hide_head()

## 原版伴舞灰烬不继承小僵尸比例。
func get_charred_visual_scale() -> float:
	return 1.0

## 隐藏外侧手臂。
func hide_outer_arm() -> void:
	_arm_hidden = true
	outer_arm_upper_sprite.hide()
	outer_arm_group.hide()

## 隐藏头部。
func hide_head() -> void:
	_head_hidden = true
	head_group.hide()

## 替换头部贴图并隐藏嘴部，不改变头部位置或动画。
func set_grossout_face(enabled: bool) -> void:
	grossout_face = enabled
	head_sprite.texture = grossout_head_texture if grossout_face else normal_head_texture
	face_node.visible = not grossout_face

func start_attack() -> void:
	is_idle = false
	is_attacking = true
	_set_dance_mirrored(false)
	animation_state = AnimationState.Eat
	attack_state_changed.emit(true)

func start_walk() -> void:
	is_idle = false
	is_attacking = false
	_apply_dance_animation()
	attack_state_changed.emit(false)

func start_die() -> void:
	is_attacking = false
	_set_dance_mirrored(false)
	animation_state = AnimationState.Death

func start_mowed() -> void:
	is_attacking = false
	is_mowed = true
	_set_dance_mirrored(false)
	animation_state = AnimationState.Mowed

## 更新领队共享的舞步帧。
func set_dance_frame(value: int) -> void:
	_dance_frame = value
	if animation_state != AnimationState.Death and not is_mowed and not is_attacking:
		_apply_dance_animation()
	_set_dance_mirrored(not is_attacking and value in [12, 13, 14, 18, 19, 20])

func _apply_dance_animation() -> void:
	var desired := AnimationState.Walk if _dance_frame <= 11 else AnimationState.ArmRaise
	if animation_state == desired:
		return
	animation_state = desired
	if desired == AnimationState.ArmRaise and _dance_frame == 12:
		animation_tree.set("parameters/StateMachine/ArmRaise/TimeSeek/seek_request", ARM_RAISE_SEEK)

func _set_dance_mirrored(value: bool) -> void:
	if value == _dance_mirrored:
		return
	_dance_mirrored = value
	if body:
		var mirror_sign := -1.0 if value else 1.0
		body.scale.x = absf(body.scale.x) * get_mirror_sign() * mirror_sign

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()
