class_name NormalZombieBase extends Zombie
## 普通僵尸家族的本体，管理动画、身体部件和泳圈等外观

enum AnimationState {
	Idle,
	Walk,
	Eat,
	Dance,
	Swim,
	Death,
	WaterDeath,
	Mowed
}

## 死亡动画结束时触发
signal death_animation_end

## 啃咬动画应当造成伤害时触发
signal eat_animation_trigger

## 碾压动画结束时触发
signal mowed_animation_end

## 攻击动画开始时触发
signal attack_started

## 行走动画开始时触发
signal walk_started

## 死亡动画开始时触发
signal death_started

@export var shield_drop_marker: Marker2D

@export var bucket_drop_marker: Marker2D

@export var cone_drop_marker: Marker2D

@export var animation_state: AnimationState = AnimationState.Idle

## 待机姿态编号：0、1。
@export var idle_state: int = 0

## 行走姿态编号：0、1。
@export var walk_state: int = 0

## 死亡姿态编号：0、1、2；2 为稀有的长死亡动画。
@export var death_state: int = 0

## 三种死亡动画各自的播放倍率。
var death_time_scales: Array[float] = []

## 是否在进行攻击
@export var is_attacking: bool = false

## 是否被碾压
@export var is_mowed: bool = false

@export var ducky_tube_node: Node2D

## 通常豁免身体裁剪、但在升起表现中需要一起裁剪的部件。
@export var pool_rise_clip_nodes: Array[Node] = []

@export var hair_node: Sprite2D

## 整个头部的容器，掉头时连同脸部和帽子一起隐藏。
@export var head_group: Node2D

## 下臂与手部的容器，断臂时整体隐藏。
@export var outer_arm_lower_group: Node2D

@export var outer_arm_upper_sprite: Sprite2D

@export var outer_arm_upper_texture_with_bone: Texture2D

@export var ground_node: Node2D

## 下臂精灵，供掉落物读取实际绘制位置和旋转。
@export var outer_arm_lower_sprite: Sprite2D

## 头部精灵，供表情切换和掉落物定位使用。
@export var head_sprite: Sprite2D

@export var bite_particle_marker: Marker2D

## 头部掉落物的中心锚点，跟随头部动画；生成时读取位置和朝向。
@export var head_drop_marker: Marker2D

## 手臂掉落物的中心锚点，跟随下臂动画；不把部件缩放重复应用于碎片。
@export var arm_drop_marker: Marker2D

## 泳池突袭时附着在普通头部上的海草。
@export var head_seaweed_node: Sprite2D

## 泳池突袭时附着在外侧上臂上的海草。
@export var outer_arm_seaweed_node: Sprite2D

## 泳池突袭时附着在泳圈上的海草。
@export var ducky_tube_seaweed_node: Sprite2D

## 包含下颌和舌头等恶心状态下需要隐藏的脸部零件。
@export var face_node: CanvasItem

## 吐舌头变体的舌头节点。
@export var tongue_node: Sprite2D

## 恶心头的贴图
@export var grossout_head_texture: Texture2D

## 正常头的贴图
@export var normal_head_texture: Texture2D

var grossout_face := false

## 生成时决定的外观变体，读档时沿用保存的结果。
var has_tongue := false

## 是否有海草装饰
var has_pool_rise_seaweed := false

func _ready():
	normal_head_texture = head_sprite.texture
	if is_restoring:
		_apply_death_time_scales()
		return
	has_tongue = randi_range(0, 4) == 0
	tongue_node.show()
	tongue_node.modulate.a = 1.0 if has_tongue else 0.0
	idle_state = randi_range(0, 1)
	walk_state = randi_range(0, 1)
	death_state = randi_range(0, 1)
	if randf() < 0.01:
		death_state = 2
	_randomize_death_time_scales()
	is_idle = false

func save() -> Dictionary:
	var data := super.save()
	data["idle_state"] = idle_state
	data["walk_state"] = walk_state
	data["death_state"] = death_state
	data["death_time_scales"] = death_time_scales.duplicate()
	data["is_attacking"] = is_attacking
	data["is_mowed"] = is_mowed
	data["ducky_tube_visible"] = ducky_tube_node.visible
	data["has_pool_rise_seaweed"] = has_pool_rise_seaweed
	data["has_tongue"] = has_tongue

	data["animation_state"] = animation_state

	var state_machine_playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var top_state := state_machine_playback.get_current_node()

	match top_state:
		"Idle", "Walk", "Death":
			var sub_state_machine_playback = animation_tree.get("parameters/StateMachine/%s/playback" % top_state) as AnimationNodeStateMachinePlayback
			var sub_state := sub_state_machine_playback.get_current_node()
			data["full_animation_state"] = sub_state
			data["anim_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [top_state, sub_state])
		"Eat", "Swim", "WaterDeath", "Mowed":
			data["full_animation_state"] = top_state
			data["anim_position"] = animation_tree.get(
				"parameters/StateMachine/%s/%s/current_position" % [top_state, top_state]
			)

	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	has_tongue = data["has_tongue"]
	tongue_node.show()
	tongue_node.modulate.a = 1.0 if has_tongue else 0.0
	idle_state = data.get("idle_state", idle_state)
	walk_state = data.get("walk_state", walk_state)
	death_state = data.get("death_state", death_state)
	death_time_scales.assign(data.get("death_time_scales", death_time_scales))
	if death_time_scales.size() < 3:
		_randomize_death_time_scales()
	else:
		_apply_death_time_scales()

	is_attacking = data.get("is_attacking", is_attacking)
	is_mowed = data.get("is_mowed", is_mowed)
	set_ducky_tube_visible(data.get("ducky_tube_visible", ducky_tube_node.visible))
	has_pool_rise_seaweed = data.get("has_pool_rise_seaweed", false)
	add_post_restore(func(_context: RestoreContext) -> void:
		if has_pool_rise_seaweed:
			show_pool_rise_seaweed()
	)

	animation_state = data.get("animation_state", animation_state)

	var full_animation_state := data.get("full_animation_state", &"") as StringName
	var animation_position: float = data.get("anim_position", 0.0)
	_restore_animation_snapshot(full_animation_state, animation_position)

## 胡须是纯视觉开关；使用 modulate，避免覆盖原动画的 self_modulate 轨道。
func set_mustache_enabled(value: bool) -> void:
	(head_group.get_node("Zombie_mustache") as CanvasItem).modulate.a = 1.0 if value else 0.0

func hide_outer_arm():
	outer_arm_upper_sprite.texture = outer_arm_upper_texture_with_bone
	outer_arm_lower_group.hide()

func hide_head():
	head_group.hide()

## 显示泳池突袭的普通头部、手臂和泳圈海草装饰。
func show_pool_rise_seaweed() -> void:
	has_pool_rise_seaweed = true
	for seaweed in [head_seaweed_node, outer_arm_seaweed_node, ducky_tube_seaweed_node]:
		seaweed.rotation = randf_range(-PI, PI)
		seaweed.scale = Vector2.ONE * randf_range(0.6, 0.8)
		seaweed.show()

## 按原版方式覆盖 anim_head1 的图片，并隐藏下颌与舌头。
func set_grossout_face(enabled: bool) -> void:
	grossout_face = enabled
	head_sprite.texture = grossout_head_texture if grossout_face else normal_head_texture
	face_node.visible = not grossout_face

## 只控制泳圈显隐，不判断所在场地或行类型。
func set_ducky_tube_visible(enabled: bool) -> void:
	ducky_tube_node.visible = enabled

## 切换为啃咬表现，首次切换时通知持盾等附属组件。
func start_attack():
	var changed := not is_attacking
	is_idle = false
	is_attacking = true
	animation_state = AnimationState.Eat
	if changed:
		attack_started.emit()

## 结束啃咬，切换为行走表现。
func start_walk():
	var changed := is_attacking
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Walk
	if changed:
		walk_started.emit()

## 结束啃咬，切换为游泳表现；是否入水由移动组件决定。
func start_swim() -> void:
	var changed := is_attacking
	is_idle = false
	is_attacking = false
	animation_state = AnimationState.Swim
	if changed:
		walk_started.emit()

## 切换陆地死亡动画并通知附属组件。
func start_die():
	is_attacking = false
	animation_state = AnimationState.Death
	death_started.emit()

## 切换水中死亡动画并通知附属组件。
func start_water_die() -> void:
	is_attacking = false
	animation_state = AnimationState.WaterDeath
	death_started.emit()

## 切换为被割草机压倒的表现。
func start_mowed():
	is_mowed = true
	is_attacking = false
	animation_state = AnimationState.Mowed

## 返回 anim_name（动画库名称）、pos（叶节点播放秒数）、delta（本次推进秒数）。
## delta 已包含各层 TimeScale；零时间刷新只改变姿态，不产生玩法位移。
## 过渡期间只返回目标动画，不混入退出动画的轨道值。
func get_current_animation_info() -> Dictionary:
	var state_machine_playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var top_state := state_machine_playback.get_current_node()
	var leaf := String(top_state)
	var path := "StateMachine/%s" % top_state
	match top_state:
		&"Idle", &"Walk", &"Death":
			var sub_state_machine_playback = animation_tree.get("parameters/StateMachine/%s/playback" % top_state) as AnimationNodeStateMachinePlayback
			leaf = String(sub_state_machine_playback.get_current_node())
			path += "/" + leaf
		&"Eat", &"Swim", &"WaterDeath", &"Mowed":
			pass
		_:
			return {"anim_name": "", "pos": 0.0, "delta": 0.0}
	if leaf in ["", "Start", "End"]:
		return {"anim_name": &"", "pos": 0.0, "delta": 0.0}
	return GroundTrackMotion.read_leaf(animation_tree, path + "/" + leaf)

func _randomize_death_time_scales() -> void:
	death_time_scales.clear()
	for _index in 3:
		death_time_scales.append(randf_range(24.0 / 12.0, 30.0 / 12.0))
	_apply_death_time_scales()

func _apply_death_time_scales() -> void:
	if not animation_tree or death_time_scales.size() < 3:
		return
	var states := [&"Death_1", &"Death_2", &"SuperLongDeath"]
	for index in states.size():
		animation_tree.set(
			"parameters/StateMachine/Death/%s/TimeScale/scale" % states[index],
			death_time_scales[index]
		)

func _restore_animation_snapshot(full_animation_state: StringName, animation_position: float) -> void:
	if full_animation_state.is_empty():
		return
	var top_state: String
	match full_animation_state:
		"Idle_1", "Idle_2":
			top_state = "Idle"
		"Walk_1", "Walk_2":
			top_state = "Walk"
		"Death_1", "Death_2", "SuperLongDeath":
			top_state = "Death"
		_:
			top_state = full_animation_state

	var state_machine_playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback

	state_machine_playback.start(top_state, true)
	var seek_path: String
	match top_state:
		"Idle", "Walk", "Death":
			var sub_state := full_animation_state
			var sub_playback := animation_tree.get("parameters/StateMachine/%s/playback" % top_state) as AnimationNodeStateMachinePlayback
			if sub_playback:
				sub_playback.start(sub_state, true)
			seek_path = "parameters/StateMachine/%s/%s/TimeSeek/seek_request" % [top_state, sub_state]
		"Eat", "Swim", "WaterDeath", "Mowed":
			seek_path = "parameters/StateMachine/%s/TimeSeek/seek_request" % top_state

	if not seek_path.is_empty():
		animation_tree.set(seek_path, animation_position)

func _on_death_animation_end():
	death_animation_end.emit()

func _on_eat_animation_trigger():
	eat_animation_trigger.emit()

func _on_mowed_animation_end():
	mowed_animation_end.emit()
