class_name CatapultZombie extends Zombie
## 投石车僵尸的行进、投篮、爆胎和弹药外观。

enum AnimationState {
	Idle,
	Shoot,
	Walk,
	Bounce
}

## 投篮动画到达发射帧时发出。
signal animation_shoot
## 投篮动画结束时发出。
signal animation_shoot_end

## 当前动画状态。
@export var animation_state := AnimationState.Idle
## 篮球离开投篮杆的位置。
@export var basketball_spawn_marker: Marker2D
## 持续冒烟效果的挂点。
@export var smoke_effect_marker: Marker2D
## 爆胎碎片的生成位置。
@export var tire_effect_marker: Marker2D
## 车辆爆炸效果的生成位置。
@export var explosion_effect_marker: Marker2D
## 篮筐内按弹药量依次隐藏的篮球节点。
@export var basketball_nodes: Array[CanvasItem]

## 行进动画倍率，首次入场与投篮后恢复行进略有不同。
var walk_time_scale := 5.5 / 12.0

func _ready() -> void:
	if not is_restoring:
		is_idle = false
	animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", walk_time_scale)

var _damage_smoke: ZomboniSmoke

func save() -> Dictionary:
	var data := super.save()
	data["walk_time_scale"] = walk_time_scale
	data["damage_smoke"] = _damage_smoke.save() if is_instance_valid(_damage_smoke) else {}
	data["animation_state"] = animation_state
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state := playback.get_current_node()
	data["full_animation_state"] = state
	if state not in [&"", &"Start", &"End"]:
		data["anim_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	walk_time_scale = data["walk_time_scale"]
	animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", walk_time_scale)
	var smoke_data: Dictionary = data["damage_smoke"]
	if not smoke_data.is_empty():
		add_post_restore(func(_context: RestoreContext) -> void:
			_create_damage_smoke(smoke_data)
		)
	animation_state = data.get("animation_state", animation_state)
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

## 从行走或待机状态重新开始一次投篮动画。
func start_shooting() -> void:
	animation_state = AnimationState.Shoot
	var playback := animation_tree.get(
		"parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Shoot", true)

## 立即进入地刺爆胎动画。
func start_flat_tire_animation() -> void:
	animation_state = AnimationState.Bounce
	var playback := animation_tree.get(
		"parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Bounce", true)

func start_walk() -> void:
	if animation_state != AnimationState.Walk:
		walk_time_scale = 6.0 / 12.0
		animation_tree.set("parameters/StateMachine/Walk/TimeScale/scale", walk_time_scale)
	is_idle = false
	animation_state = AnimationState.Walk

func start_idle() -> void:
	animation_state = AnimationState.Idle

## 按剩余弹药隐藏篮筐里的四颗可见篮球。
func show_ammo(remaining_ammo: int) -> void:
	for index in basketball_nodes.size():
		basketball_nodes[index].visible = remaining_ammo > index

func _on_animation_shoot() -> void:
	animation_shoot.emit()

func _on_animation_shoot_end() -> void:
	animation_shoot_end.emit()

## 开始持续冒烟；同一车辆只保留一个效果实例。
func start_damage_smoke() -> void:
	if not is_instance_valid(_damage_smoke):
		_create_damage_smoke({})

func _create_damage_smoke(saved_data: Dictionary) -> void:
	_damage_smoke = Global.entity_registry.create(&"zomboni_smoke") as ZomboniSmoke
	if not saved_data.is_empty():
		_damage_smoke.restore(saved_data)
	smoke_effect_marker.add_child(_damage_smoke)
	_damage_smoke.position = Vector2.ZERO
