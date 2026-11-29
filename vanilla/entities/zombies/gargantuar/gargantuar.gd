class_name Gargantuar extends Zombie
## 巨人僵尸

enum AnimationState {
	Idle,
	Walk,
	Smash,
	Throw,
	Death
}

signal smash_animation_trigger
signal smash_animation_end
signal throw_animation_trigger
signal throw_animation_end
signal death_animation_end

@export var animation_state := AnimationState.Idle
@export var is_attacking := false

@export var imp_throw_marker: Marker2D
@export var ground_node: Node2D
@export var carried_imp_nodes: Array[CanvasItem]

@export var body_sprite: Sprite2D
@export var lower_arm_sprite: Sprite2D
@export var foot_sprite: Sprite2D
@export var head_sprite: Sprite2D
@export var body_damaged_1_texture: Texture2D
@export var body_damaged_2_texture: Texture2D
@export var lower_arm_damaged_texture: Texture2D
@export var foot_damaged_texture: Texture2D
@export var head_damaged_texture: Texture2D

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

func start_walk() -> void:
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk

func start_smash() -> void:
	is_attacking = true
	animation_state = AnimationState.Smash

func start_throw() -> void:
	is_attacking = false
	animation_state = AnimationState.Throw

func start_die() -> void:
	is_attacking = false
	animation_state = AnimationState.Death
	
func hide_carried_imp() -> void:
	for node in carried_imp_nodes:
		node.modulate.a = 0.0

func apply_damage_stage(stage: int) -> void:
	if stage >= 1:
		body_sprite.texture = body_damaged_2_texture if stage >= 2 else body_damaged_1_texture
		lower_arm_sprite.texture = lower_arm_damaged_texture
	if stage >= 2:
		foot_sprite.texture = foot_damaged_texture
		head_sprite.texture = head_damaged_texture

func _on_smash_animation_trigger() -> void:
	smash_animation_trigger.emit()

func _on_smash_animation_end() -> void:
	smash_animation_end.emit()

func _on_throw_animation_trigger() -> void:
	throw_animation_trigger.emit()

func _on_throw_animation_end() -> void:
	throw_animation_end.emit()

func _on_death_animation_end() -> void:
	death_animation_end.emit()

func _on_death_fall() -> void:
	if not _can_play_death_fall():
		return
	super._on_death_fall()
	Global.audio_manager.play_sfx(&"gargantuar_thump")

## 死亡动画的两次触地事件；定位动画和恢复存档时不触发。
func _on_death_shake(amplitude: Vector2) -> void:
	if not placed or is_restoring or not context is Board or animation_state != AnimationState.Death or get_current_animation_info().delta <= 0.0:
		return
	(context as Board).camera.shake(amplitude, 0.12)
