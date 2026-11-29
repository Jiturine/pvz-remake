class_name BalloonZombie extends Zombie
## 气球僵尸

enum AnimationState {
	Idle,
	Pop,
	Walk,
	Eat,
	Death
}

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 爆球动画结束时触发。
signal animation_pop_end

## 死亡动画结束时触发。
signal death_animation_end

@export var animation_state := AnimationState.Idle:
	set(value):
		animation_state = value
		_sync_balloon_visibility()
@export var is_attacking := false

@export var ground_node: Node2D
@export var balloon_sprite: Sprite2D
@export var head_group: Node2D
@export var outer_arm_upper_sprite: Sprite2D
@export var outer_arm_group: Node2D
@export var outer_arm_lower_sprite: Sprite2D
@export var propeller_player: AnimationPlayer

## 掉落物的中心锚点，跟随对应部件的动画。
@export var propeller_drop_marker: Marker2D
@export var hat_drop_marker: Marker2D
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D
@export var bite_particle_marker: Marker2D

var propeller_spinning := true
var is_mowed := false

## 死亡动画的随机播放倍率，随存档保存。
var death_time_scale := 2.0

func _ready() -> void:
	if not is_restoring:
		death_time_scale = randf_range(2.0, 2.5)
		is_idle = false
		propeller_player.play(&"Spin")
	_apply_propeller_speed()
	_apply_death_time_scale()
	_sync_balloon_visibility()

func save() -> Dictionary:
	var data := super.save()
	data["death_time_scale"] = death_time_scale
	data["animation_state"] = animation_state
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["propeller_spinning"] = propeller_spinning
	data["propeller_position"] = propeller_player.current_animation_position
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state := playback.get_current_node()
	data["full_animation_state"] = state
	if state not in [&"", &"Start", &"End"]:
		data["anim_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	death_time_scale = data["death_time_scale"]
	_apply_death_time_scale()
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", is_attacking)
	is_mowed = data.get("is_mowed", false)
	propeller_spinning = data["propeller_spinning"]
	propeller_player.play(&"Spin")
	propeller_player.seek(data["propeller_position"], true)
	_apply_propeller_speed()
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

func hide_outer_arm() -> void:
	outer_arm_upper_sprite.hide()
	outer_arm_group.hide()

func hide_head() -> void:
	head_group.hide()

func start_attack() -> void:
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat

func start_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

func pop_balloon() -> void:
	is_attacking = false
	animation_state = AnimationState.Pop
	set_propeller_spinning(false)

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death

func start_mowed() -> void:
	is_mowed = true
	start_die()

## 螺旋桨是独立动画；暂停时不影响主体 AnimationTree。
func set_propeller_spinning(spinning: bool) -> void:
	propeller_spinning = spinning
	_apply_propeller_speed()

func _apply_propeller_speed() -> void:
	propeller_player.speed_scale = 1.0 if propeller_spinning else 0.0

## 完整气球不参与动画混合，爆球当帧隐藏；读档和预览也通过状态同步。
func _sync_balloon_visibility() -> void:
	if balloon_sprite != null:
		balloon_sprite.visible = animation_state == AnimationState.Idle

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_animation_pop_end() -> void:
	animation_pop_end.emit()

func _apply_death_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Death/TimeScale/scale", death_time_scale)

func _on_death_animation_end() -> void:
	death_animation_end.emit()
