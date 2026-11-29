class_name DolphinRiderZombie extends Zombie
## 海豚骑士

## 死亡动画结束事件。
signal death_animation_end

## 啃咬伤害方法轨道事件。
signal eat_animation_trigger

## 碾压动画结束事件。
signal mowed_animation_end

## 开始显示啃咬动画。
signal attack_started

## 开始显示游泳动画。
signal walk_started

## 开始显示死亡或碾压动画。
signal death_started

## 入水动画的水花时机。
signal jump_in_pool_splash

## 跨越动画的水花时机。
signal dolphin_jump_splash

## 跨越动画结束事件。
signal dolphin_jump_end

enum AnimationState {
	Idle,
	WalkDolphin,
	JumpInPool,
	Ride,
	DolphinJump,
	Swim,
	Eat,
	Walk,
	Death,
	Mowed
}

## 当前主动画状态。
@export var animation_state := AnimationState.Idle

## 当前是否显示啃咬动画。
var is_attacking := false

## 当前是否显示碾压动画。
var is_mowed := false

## 当前实例的随机死亡动画倍率，随存档保存。
var death_time_scale := 2.0

## 头部外观根节点。
@export var head_group: Node2D

## 头部主贴图节点。
@export var head_sprite: Sprite2D

## 外侧下臂及手掌的外观根节点。
@export var outer_arm_group: Node2D

## 外侧上臂贴图节点。
@export var outer_arm_upper_sprite: Sprite2D

## 断臂后的上臂贴图。
@export var outer_arm_upper_texture_with_bone: Texture2D

## 外侧下臂贴图节点。
@export var outer_arm_lower_sprite: Sprite2D

## 动画根位移节点。
@export var ground_node: Node2D

## 啃咬粒子生成点。
@export var bite_particle_marker: Marker2D

## 对应居中碎片的生成位置与朝向，随本体动画移动。
@export var head_drop_marker: Marker2D

@export var arm_drop_marker: Marker2D

func _ready() -> void:
	if not is_restoring:
		is_idle = false
		death_time_scale = randf_range(2.0, 2.5)
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func save() -> Dictionary:
	var data := super.save()
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["death_time_scale"] = death_time_scale
	data["full_animation_state"] = playback.get_current_node()
	data["anim_position"] = playback.get_current_play_position()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", false)
	is_mowed = data.get("is_mowed", false)
	death_time_scale = data["death_time_scale"]
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)
	var full_animation_state: StringName = data.get("full_animation_state", &"WalkDolphin")
	var animation_position: float = data.get("anim_position", 0.0)
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(full_animation_state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % full_animation_state, animation_position)

func get_current_animation_info() -> Dictionary:
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	match playback.get_current_node():
		&"DolphinJump": return GroundTrackMotion.read_leaf(animation_tree, "StateMachine/DolphinJump/Jump")
		&"WalkDolphin": return GroundTrackMotion.read_leaf(animation_tree, "StateMachine/WalkDolphin/DolphinSwim")
	return super.get_current_animation_info()

## 隐藏外侧下臂和手掌，显示断臂贴图。
func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
	outer_arm_group.hide()

## 隐藏头部
func hide_head() -> void:
	head_group.hide()

func start_attack() -> void:
	if is_attacking:
		return
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat
	attack_started.emit()

func start_walk() -> void:
	if not is_attacking:
		return
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Swim
	walk_started.emit()

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death
	death_started.emit()

func start_mowed() -> void:
	is_mowed = true
	is_attacking = false
	animation_state = AnimationState.Mowed
	death_started.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()

func _on_jump_in_pool_splash() -> void:
	jump_in_pool_splash.emit()

func _on_dolphin_jump_splash() -> void:
	dolphin_jump_splash.emit()

func _on_dolphin_jump_end() -> void:
	dolphin_jump_end.emit()
