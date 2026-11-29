class_name ZombieYeti extends Zombie
## 雪人僵尸

enum AnimationState {
	Idle,
	Walk,
	Eat,
	Death
}

## 死亡动画结束时触发。
signal death_animation_end

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

@export var animation_state := AnimationState.Idle
@export var is_attacking := false

@export var ground_node: Node2D
@export var head_group: Node2D

## 断臂后隐藏的整条外侧手臂。
@export var outer_arm_group: Node2D
@export var outer_arm_lower_sprite: Sprite2D

## 掉落物的中心锚点，跟随对应部件的动画。
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D
@export var bite_particle_marker: Marker2D

func _ready() -> void:
	if not is_restoring:
		is_idle = false

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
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
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

## 隐藏断裂后的外侧手臂。
func hide_outer_arm() -> void:
	outer_arm_group.hide()

## 隐藏掉落后的头部。
func hide_head() -> void:
	head_group.hide()

func start_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

## 播放行走动画。
func start_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

## 播放死亡动画。
func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()
