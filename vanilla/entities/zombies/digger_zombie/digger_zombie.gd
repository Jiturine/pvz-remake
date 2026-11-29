class_name DiggerZombie extends Zombie
## 矿工僵尸

enum AnimationState {
	Idle,
	Dig,
	Drill,
	Landing,
	Dizzy,
	Walk,
	Eat,
	Death
}

## 出土钻地动画结束时触发。
signal animation_drill_end

## 眩晕动画完成一轮时触发。
signal dizzy_animation_cycle_end

## 眩晕动画开始时触发。
signal dizzy_animation_start

## 啃咬动画应当造成伤害时触发。
signal eat_animation_trigger

## 出土落地动画结束时触发。
signal animation_landing_end

## 死亡动画结束时触发。
signal death_animation_end

@export var animation_state := AnimationState.Idle
@export var is_attacking := false

@export var ground_node: Node2D
@export var head_group: Node2D
@export var outer_arm_upper_sprite: Sprite2D
@export var outer_arm_upper_texture_with_bone: Texture2D
@export var outer_arm_lower_sprite: Sprite2D
@export var outer_arm_upper_group: Node2D
@export var outer_arm_group: Node2D
@export var pickaxe_node: Sprite2D
@export var pickaxe_group: Node2D
@export var helmet_node: Sprite2D

@export var helmet_texture: Texture2D
@export var helmet_damaged_1_texture: Texture2D
@export var helmet_damaged_2_texture: Texture2D

## 掉落物的中心锚点，跟随对应部件的动画。
@export var helmet_drop_marker: Marker2D
@export var head_drop_marker: Marker2D
@export var arm_drop_marker: Marker2D
@export var bite_particle_marker: Marker2D

@export var digger_rise_particle_marker: Marker2D
@export var digger_dirt_marker: Marker2D
@export var digger_tunnel_marker: Marker2D

var _digging_effect: DiggerTunnel

func _ready() -> void:
	if not is_restoring:
		is_idle = false

func save() -> Dictionary:
	var data := super.save()
	data["digging_effect"] = _digging_effect.save() if is_instance_valid(_digging_effect) else {}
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
	var digging_data: Dictionary = data["digging_effect"]
	if not digging_data.is_empty():
		add_post_restore(func(_context: RestoreContext) -> void:
			_create_digging_effect(digging_data)
		)
	animation_state = data.get("animation_state", animation_state)
	is_attacking = data.get("is_attacking", is_attacking)
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

func hide_outer_arm() -> void:
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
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

func start_die() -> void:
	stop_digging_effect()
	is_attacking = false
	animation_state = AnimationState.Death

## 持续挖土效果随挂点移动，由本体统一持有。
func start_digging_effect() -> void:
	if not is_instance_valid(_digging_effect):
		_create_digging_effect({})

func stop_digging_effect() -> void:
	if is_instance_valid(_digging_effect):
		_digging_effect.stop()

func spawn_rise_effect() -> void:
	var board := context as Board
	var point := (Component.require_comp(self, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_ground_z(point)
	var rise := Global.entity_registry.create(&"digger_rise") as DiggerRise
	rise.z_as_relative = false
	rise.z_index = z_index + 1
	board.add_effect(rise, board.coord_3d_to_2d(point))

func _on_dizzy_animation_start() -> void:
	dizzy_animation_start.emit()

func _on_eat_animation_trigger() -> void:
	eat_animation_trigger.emit()

func _on_animation_landing_end() -> void:
	animation_landing_end.emit()

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_animation_drill_end() -> void:
	animation_drill_end.emit()

func _on_dizzy_animation_cycle_end() -> void:
	dizzy_animation_cycle_end.emit()

func _create_digging_effect(saved_data: Dictionary) -> void:
	_digging_effect = Global.entity_registry.create(&"digger_tunnel") as DiggerTunnel
	if not saved_data.is_empty():
		_digging_effect.restore(saved_data)
	digger_tunnel_marker.add_child(_digging_effect)
