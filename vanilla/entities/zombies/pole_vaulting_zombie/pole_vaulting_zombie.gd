class_name PoleVaultingZombie extends Zombie
## 撑杆僵尸

enum AnimationState {
	Idle,
	Run,
	Jump,
	Walk,
	Eat,
	Death,
	Mowed
}

## 行走动画结束时触发。
signal walk_animation_end

## 死亡动画结束时触发。
signal death_animation_end

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 碾压动画结束时触发。
signal mowed_animation_end

## 碾压动画开始时触发，供组件结算跳跃中的位置。
signal mowed_started

## 跳跃动画结束时触发。
signal jump_animation_end

@export var animation_state: AnimationState = AnimationState.Idle

## 死亡动画的播放倍率。
var death_time_scale := 2.0

## 是否在进行攻击。
var is_attacking := false

## 是否被碾压。
var is_mowed := false

## 整个头部的容器，掉头时连同脸部一起隐藏。
@export var head_group: Node2D

## 下臂与手部的容器，断臂时整体隐藏。
@export var outer_arm_lower_group: Node2D

@export var outer_arm_upper_sprite: Sprite2D

@export var outer_arm_upper_texture_with_bone: Texture2D

@export var inner_arm_node: Node2D

@export var pole_node: Node2D

@export var ground_node: Node2D

## 下臂精灵，供掉落物读取实际绘制位置和旋转。
@export var outer_arm_lower_sprite: Sprite2D

## 头部精灵，供表情切换和掉落物定位使用。
@export var head_sprite: Sprite2D

@export var bite_particle_marker: Marker2D

## 头部掉落物的中心锚点，跟随头部动画。
@export var head_drop_marker: Marker2D

## 手臂掉落物的中心锚点，跟随下臂动画。
@export var arm_drop_marker: Marker2D

## 恶心表情时整体隐藏的嘴部，内部动画仍由原轨道控制。
@export var face_node: CanvasItem

## 恶心头的贴图。
@export var grossout_head_texture: Texture2D

## 正常头的贴图。
@export var normal_head_texture: Texture2D

var grossout_face := false

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_apply_death_time_scale()

func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["animation_state"] = animation_state
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["full_animation_state"] = playback.get_current_node()
	data["anim_position"] = playback.get_current_play_position()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", false)
	is_mowed = data.get("is_mowed", false)
	death_time_scale = data.get("death_time_scale", death_time_scale)
	_apply_death_time_scale()
	var full_animation_state: StringName = data.get("full_animation_state", &"Run")
	var animation_position: float = data.get("anim_position", 0.0)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(full_animation_state, true)
	animation_tree.set(
		"parameters/StateMachine/%s/TimeSeek/seek_request" % full_animation_state,
		animation_position,
	)

## 显示上臂骨头并隐藏下臂与手部。
func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
	outer_arm_lower_group.hide()

## 隐藏头部、内侧手臂和撑杆，保留各部件动画。
func hide_head() -> void:
	head_group.hide()
	inner_arm_node.hide()
	hide_pole()

## 隐藏撑杆，不改变跳跃或行走状态。
func hide_pole() -> void:
	pole_node.hide()

## 替换头部贴图并隐藏嘴部，不改变头部位置或动画。
func set_grossout_face(enabled: bool) -> void:
	grossout_face = enabled
	head_sprite.texture = grossout_head_texture if grossout_face else normal_head_texture
	face_node.visible = not grossout_face

## 切换为啃咬表现。
func start_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

## 切换为行走表现
func start_walk(immediate := false) -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk
	if immediate:
		var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		playback.start(&"Walk", true)
		animation_tree.advance(0.0)

## 切换为死亡表现，使用本体保存的死亡播放倍率。
func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death
	_apply_death_time_scale()

## 切换为碾压表现，并通知组件结算跳跃位置。
func start_mowed() -> void:
	is_attacking = false
	is_mowed = true
	animation_state = AnimationState.Mowed
	mowed_started.emit()

## Jump 的叶节点名称不同于状态名，其余分支沿用基类采样。
func get_current_animation_info() -> Dictionary:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if playback.get_current_node() == &"Jump":
		return GroundTrackMotion.read_leaf(animation_tree, "StateMachine/Jump/Animation")
	return super.get_current_animation_info()

func _on_walk_animation_end() -> void:
	walk_animation_end.emit()

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()

func _on_jump_animation_end() -> void:
	jump_animation_end.emit()

func _on_vault_sound(sound: StringName) -> void:
	if placed and not is_restoring and context is Board and animation_state == AnimationState.Jump and get_current_animation_info().delta > 0.0:
		Global.audio_manager.play_sfx(sound)
