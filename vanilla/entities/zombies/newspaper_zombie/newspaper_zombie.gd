class_name NewspaperZombie extends Zombie
## 读报僵尸

enum AnimationState {
	Idle,
	Walk,
	Eat,
	WalkNoPaper,
	EatNoPaper,
	Gasp,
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

## 攻击动画开始时触发。
signal attack_started

## 行走动画开始时触发。
signal walk_started

## 死亡或碾压动画开始时触发。
signal death_started

## 喘气动画结束时触发，供玩法组件进入狂暴阶段。
signal gasp_animation_end

@export var animation_state: AnimationState = AnimationState.Idle

## 死亡动画的播放倍率。
var death_time_scale := 2.0

## 是否在进行攻击。
var is_attacking := false

## 是否被碾压。
var is_mowed := false

## 是否显示喘气姿态。
var is_gasping := false

## 是否使用无报纸姿态及狂暴表情。
var is_mad := false

## 整个头部的容器，掉头时连同脸部一起隐藏。
@export var head_group: Node2D

@export var outer_arm_upper_sprite: Sprite2D

@export var outer_arm_upper_texture_with_bone: Texture2D

## 下臂与手部分别由独立动画轨道控制，断臂时一起隐藏。
@export var outer_arm_lower_sprite: Sprite2D

@export var outer_arm_hand_sprite: Sprite2D

@export var ground_node: Node2D

## 头部精灵，供表情切换和掉落物定位使用。
@export var head_sprite: Sprite2D

@export var bite_particle_marker: Marker2D

## 头部掉落物的中心锚点，跟随头部动画。
@export var head_drop_marker: Marker2D

## 手臂掉落物的中心锚点，跟随下臂动画。
@export var arm_drop_marker: Marker2D

## 眼镜掉落物的生成位置与朝向。
@export var glasses_drop_marker: Marker2D

## 报纸掉落物的生成位置与朝向。
@export var paper_drop_marker: Marker2D

@export var paper_node: Sprite2D

## 报纸独立的受伤高亮层。
@export var paper_effect_layer: EffectLayer

@export var paper_texture_1: Texture2D

@export var paper_texture_2: Texture2D

@export var paper_texture_3: Texture2D

## 恶心表情时整体隐藏的嘴部，内部动画仍由原轨道控制。
@export var face_node: CanvasItem

## 恶心头的贴图。
@export var grossout_head_texture: Texture2D

## 正常头的贴图。
@export var normal_head_texture: Texture2D

## 喘气和狂暴时的头部贴图。
@export var mad_head_texture: Texture2D

var grossout_face := false

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_apply_death_time_scale()
	_apply_head_texture()

func _process(_delta: float) -> void:
	animation_state = _derive_animation_state()

func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["is_gasping"] = is_gasping
	data["is_mad"] = is_mad
	data["animation_state"] = animation_state
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["full_animation_state"] = playback.get_current_node()
	data["anim_position"] = playback.get_current_play_position()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	is_gasping = data.get("is_gasping", false)
	is_mad = data.get("is_mad", false)
	is_attacking = data.get("is_attacking", false)
	is_mowed = data.get("is_mowed", false)
	death_time_scale = data.get("death_time_scale", death_time_scale)
	_apply_death_time_scale()
	_apply_head_texture()
	var full_animation_state: StringName = data.get("full_animation_state", &"Walk")
	var animation_position: float = data.get("anim_position", 0.0)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(full_animation_state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % full_animation_state, animation_position)

## 显示上臂骨头并隐藏下臂与手部。
func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
	outer_arm_lower_sprite.hide()
	outer_arm_hand_sprite.hide()

## 隐藏整个头部。
func hide_head() -> void:
	head_group.hide()

## 替换头部贴图并隐藏嘴部，不改变头部位置或动画。
func set_grossout_face(enabled: bool) -> void:
	grossout_face = enabled
	_apply_head_texture()
	face_node.visible = not grossout_face

## 切换为啃咬表现，通知附属组件。
func start_attack() -> void:
	if is_gasping or animation_state == AnimationState.Death:
		return
	if not is_attacking:
		is_attacking = true
		attack_started.emit()

## 结束啃咬，切换为行走表现；喘气阶段不接受该切换。
func start_walk() -> void:
	if is_gasping:
		return
	if is_attacking:
		is_attacking = false
		walk_started.emit()

## 显示报纸掉落后的喘气动画。
func show_gasp() -> void:
	is_gasping = true
	is_attacking = false
	animation_state = AnimationState.Gasp
	_apply_head_texture()

## 显示狂暴后的头部和无报纸动画。
func show_mad() -> void:
	is_gasping = false
	is_mad = true
	_apply_head_texture()

## 切换为死亡表现并通知附属组件。
func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death
	_apply_death_time_scale()
	death_started.emit()

## 切换为碾压表现并通知附属组件卸下报纸。
func start_mowed() -> void:
	is_mowed = true
	is_attacking = false
	animation_state = AnimationState.Mowed
	death_started.emit()

## 组合等待、攻击、喘气和狂暴等外观标志，选择对应动画分支。
func _derive_animation_state() -> AnimationState:
	if is_mowed:
		return AnimationState.Mowed
	if animation_state == AnimationState.Death:
		return AnimationState.Death
	if is_gasping:
		return AnimationState.Gasp
	if is_attacking:
		return AnimationState.EatNoPaper if is_mad else AnimationState.Eat
	if is_idle:
		return AnimationState.Idle
	return AnimationState.WalkNoPaper if is_mad else AnimationState.Walk

func _apply_head_texture() -> void:
	if grossout_face:
		head_sprite.texture = grossout_head_texture
	else:
		head_sprite.texture = mad_head_texture if is_mad or is_gasping else normal_head_texture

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

func _on_gasp_animation_end() -> void:
	if is_gasping:
		gasp_animation_end.emit()
