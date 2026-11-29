class_name Zomboni extends Zombie
## 冰车僵尸

enum AnimationState {
	Drive,
	Wheelie,
	Idle,
}

@export var animation_state: AnimationState = AnimationState.Idle

## 扎胎姿态编号：0、1，对应 Wheelie1、Wheelie2。
@export var wheelie_state: int = 0

@export_group("Damage visuals")
@export var body_1_node: Sprite2D
@export var body_2_node: Sprite2D
@export var body_1_damaged_1_texture: Texture2D
@export var body_2_damaged_1_texture: Texture2D
@export var body_1_damaged_2_texture: Texture2D
@export var body_2_damaged_2_texture: Texture2D

@export_group("Effect anchors")
@export var tire_effect_marker: Node2D
@export var smoke_effect_marker: Node2D
@export var explosion_effect_marker: Node2D
@export var ice_road_marker: Marker2D
@export_group("")

@export var body_correct: Node2D

var _damage_smoke: ZomboniSmoke

func save() -> Dictionary:
	var data := super.save()
	data["damage_smoke"] = _damage_smoke.save() if is_instance_valid(_damage_smoke) else {}
	data["animation_state"] = animation_state
	data["wheelie_state"] = wheelie_state
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var top_state := playback.get_current_node()
	if top_state in [&"", &"Start", &"End"]:
		return data
	var state := top_state
	var path := "StateMachine/%s" % top_state
	if top_state == &"Wheelie":
		var wheelie := animation_tree.get("parameters/StateMachine/Wheelie/playback") as AnimationNodeStateMachinePlayback
		state = wheelie.get_current_node()
		if state in [&"", &"Start", &"End"]:
			return data
		path += "/%s" % state
	data["full_animation_state"] = state
	data["anim_position"] = animation_tree.get("parameters/%s/%s/current_position" % [path, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	var smoke_data: Dictionary = data["damage_smoke"]
	if not smoke_data.is_empty():
		add_post_restore(func(_context: RestoreContext) -> void:
			_create_damage_smoke(smoke_data)
		)
	animation_state = data.get("animation_state", animation_state)
	wheelie_state = data.get("wheelie_state", wheelie_state)
	var state: StringName = data.get("full_animation_state", &"")
	if state.is_empty() or state in [&"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var path := "parameters/StateMachine"
	if state in [&"Wheelie1", &"Wheelie2"]:
		playback.start(&"Wheelie", true)
		var wheelie := animation_tree.get("parameters/StateMachine/Wheelie/playback") as AnimationNodeStateMachinePlayback
		wheelie.start(state, true)
		path += "/Wheelie"
	else:
		playback.start(state, true)
	animation_tree.set("%s/%s/TimeSeek/seek_request" % [path, state], data.get("anim_position", 0.0))

func get_original_box_offset() -> Vector3:
	var point := body.transform * (body_correct.transform * Vector2(-6.5, 88.0))
	return Vector3(point.x / 80.0, 0.0, -point.y / 80.0)

## 换为对应损坏贴图
func apply_damage_stage(stage: int) -> void:
	match stage:
		1:
			body_1_node.texture = body_1_damaged_1_texture
			body_2_node.texture = body_2_damaged_1_texture
		2:
			body_1_node.texture = body_1_damaged_2_texture
			body_2_node.texture = body_2_damaged_2_texture

## 播放指定扎胎姿态；动画树在正常处理帧更新。
func play_wheelie(variant: int) -> void:
	wheelie_state = variant
	animation_state = AnimationState.Wheelie
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var wheelie := animation_tree.get("parameters/StateMachine/Wheelie/playback") as AnimationNodeStateMachinePlayback
	playback.travel(&"Wheelie")
	wheelie.start(&"Wheelie2" if variant == 1 else &"Wheelie1", true)

## 开始持续冒烟
func start_damage_smoke() -> void:
	if not is_instance_valid(_damage_smoke):
		_create_damage_smoke({})

func _create_damage_smoke(saved_data: Dictionary) -> void:
	_damage_smoke = Global.entity_registry.create(&"zomboni_smoke") as ZomboniSmoke
	if not saved_data.is_empty():
		_damage_smoke.restore(saved_data)
	smoke_effect_marker.add_child(_damage_smoke)
	_damage_smoke.position = Vector2.ZERO
