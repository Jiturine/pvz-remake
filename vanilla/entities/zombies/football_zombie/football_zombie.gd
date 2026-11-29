class_name FootballZombie extends Zombie
## 橄榄球僵尸

enum AnimationState {
	Idle,
	Walk,
	Eat,
	Death,
	Mowed
}

## 死亡动画结束时触发。
signal death_animation_end

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 碾压动画结束时触发。
signal mowed_animation_end

@export var animation_state: AnimationState = AnimationState.Idle

## 是否在进行攻击。
var is_attacking := false

## 是否被碾压。
var is_mowed := false

## 整个头部的容器，掉头时连同头盔和头发一起隐藏。
@export var head_group: Node2D

## 下臂和手部由独立动画轨道控制，断臂时一起隐藏。
@export var outer_arm_lower_group: Node2D

@export var outer_arm_hand_group: Node2D

@export var outer_arm_upper_sprite: Sprite2D

@export var outer_arm_upper_texture_with_bone: Texture2D

@export var ground_node: Node2D

## 下臂精灵，供掉落物读取实际绘制位置和旋转。
@export var outer_arm_lower_sprite: Sprite2D

## 头部精灵，供掉落物定位使用。
@export var head_sprite: Sprite2D

@export var bite_particle_marker: Marker2D

## 头部掉落物的中心锚点，跟随头部动画。
@export var head_drop_marker: Marker2D

## 手臂掉落物的中心锚点，跟随下臂动画。
@export var arm_drop_marker: Marker2D

@export var hair_node: Sprite2D

@export var helmet_node: Sprite2D

@export var helmet_texture_2: Texture2D

@export var helmet_texture_3: Texture2D

## 头盔掉落物的生成位置与朝向。
@export var helmet_drop_marker: Marker2D

func _ready() -> void:
	if not is_restoring:
		is_idle = false

func save() -> Dictionary:
	var data := super.save()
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
	var full_animation_state: StringName = data.get("full_animation_state", &"Walk")
	var animation_position: float = data.get("anim_position", 0.0)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(full_animation_state, true)
	animation_tree.set(
		"parameters/StateMachine/%s/TimeSeek/seek_request" % full_animation_state,
		animation_position,
	)

## 预览不装配玩法护甲组件，因此显示完整头盔；动画仍保持静止。
func setup_preview() -> void:
	super.setup_preview()
	helmet_node.show()

func setup_almanac_preview() -> void:
	super.setup_almanac_preview()
	helmet_node.show()

## 显示上臂骨头并隐藏下臂与手部。
func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
	outer_arm_lower_group.hide()
	outer_arm_hand_group.hide()

## 隐藏整个头部，包括头盔和头发。
func hide_head() -> void:
	head_group.hide()

## 切换为啃咬表现。
func start_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

## 结束啃咬，切换为行走表现。
func start_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

## 切换为死亡表现。
func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

## 切换为被割草机压倒的表现。
func start_mowed() -> void:
	is_attacking = false
	is_mowed = true
	animation_state = AnimationState.Mowed

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()
