class_name LadderZombie extends Zombie
## 扶梯僵尸

enum AnimationState {
	Idle,
	LadderWalk,
	LadderEat,
	PlaceLadder,
	Walk,
	Eat,
	Death,
	Mowed
}

signal eat_animation_trigger
signal walk_animation_end
signal death_animation_end
signal mowed_animation_end
signal attack_started
signal walk_started
signal death_started

## 放梯动画结束时触发。
signal place_ladder_animation_finished

@export var animation_state := AnimationState.Idle
@export var is_attacking := false
@export var is_mowed := false

## 对应居中碎片的生成位置与朝向，随本体动画移动。
@export var ladder_drop_marker: Marker2D
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D
@export var head_group: Node2D
@export var head_sprite: Sprite2D
@export var outer_arm_lower_group: Node2D
@export var outer_arm_upper_sprite: Sprite2D
@export var broken_outer_arm_texture: Texture2D
@export var ladder_node: Sprite2D
@export var ladder_effect_layer: EffectLayer
@export var ladder_normal: Texture2D
@export var ladder_damage_1: Texture2D
@export var ladder_damage_2: Texture2D
@export var ground_node: Node2D
@export var bite_particle_marker: Marker2D

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
	_apply_death_time_scale()

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["death_time_scale"] = death_time_scale
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state := playback.get_current_node()
	data["full_animation_state"] = state
	if state not in [&"", &"Start", &"End"]:
		data["anim_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", is_attacking)
	is_mowed = data.get("is_mowed", is_mowed)
	death_time_scale = data["death_time_scale"]
	_apply_death_time_scale()
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = broken_outer_arm_texture
	outer_arm_lower_group.hide()

func hide_head() -> void:
	head_group.hide()

## 具体动画分支由玩法组件选择。
func start_attack(state: AnimationState = AnimationState.Eat) -> void:
	var changed := not is_attacking
	is_idle = false
	is_attacking = true
	animation_state = state
	if changed:
		attack_started.emit()

func start_walk(state: AnimationState = AnimationState.Walk) -> void:
	var changed := is_attacking
	is_idle = false
	is_attacking = false
	animation_state = state
	if changed:
		walk_started.emit()

func start_place_ladder() -> void:
	is_attacking = false
	animation_state = AnimationState.PlaceLadder

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death
	death_started.emit()

func start_mowed() -> void:
	is_mowed = true
	is_attacking = false
	animation_state = AnimationState.Mowed
	death_started.emit()

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_walk_animation_end() -> void:
	walk_animation_end.emit()

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_mowed_animation_end() -> void:
	mowed_animation_end.emit()

func _on_place_ladder_animation_end() -> void:
	place_ladder_animation_finished.emit()
