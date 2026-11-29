class_name Zomboss extends Zombie
## 僵王机甲的外观与动画事件入口。
## 行为、召唤、碰撞与生命值由专用组件实现，本体不依赖具体玩法组件。

## 与主体 AnimationTree 状态对应；Idle 为图鉴及阵容展示的默认状态。
enum AnimationState {
	Idle,
	Enter,
	Spawn,
	Stomp,
	HeadEnter,
	HeadIdle,
	HeadAttack,
	HeadLeave,
	BungeeEnter,
	BungeeLeave,
	DropRV,
	Death,
}

## 入场动画完成。
signal entered
## 把召唤僵尸放到场地的时机。
signal spawn_contact
## 脚部落地并碾压植物的时机。
signal stomp_contact
## 房车落地的时机。
signal rv_landed
## 放下蹦极僵尸的时机。
signal bungees_released
## 冰火球开始成形的时机。
signal spit_effect_triggered
## 冰火球脱离口部开始移动的时机。
signal spit_contact
## 当前非循环动作结束，携带本体动画状态。
signal action_finished(state: AnimationState)
## 死亡动画结束。
signal death_finished
## 入场动画踏地事件，供玩法组件安排相机震动。
signal enter_thump

## 死亡表现开始，供战斗组件清理机甲的附属攻击。
signal death_started
## 抬头动画指定时刻请求清除寒冷状态。
signal cold_clear_requested

## 当前主体动画状态，由树中的表达式读取。
var animation_state := AnimationState.Idle:
	set(value):
		animation_state = value
		update_animation_offsets()
## 分行动画的零基行号，供 Spawn、Stomp、HeadAttack 子状态机选择。
var animation_row := 2:
	set(value):
		animation_row = value
		update_animation_offsets()
## 超出资源分支的行复用末尾动画，部件位置再按场地校正。
var animation_variant_row: int:
	get:
		return mini(animation_row, 3 if animation_state == AnimationState.Stomp else 4)

@export var spawn_parts: Array[Node2D]
@export var stomp_parts: Array[Node2D]
@export var head_parts: Array[Node2D]
## 动画资源的板面原点校正节点，由场景配置。
@export var body_correct: Node2D
## 附着于机甲头部的驾驶员。
@export var driver: ZombossDriver
## 冰火球发射时的眼部颜色层。
@export var eye_glow: Sprite2D
## 冰火球发射时的口部颜色层。
@export var mouth_glow: Sprite2D
## 按头、下颌、外手、拇指、内脚、外脚顺序配置的损伤精灵。
@export var damage_sprites: Array[Sprite2D]
## 头部两处损伤烟雾及濒死时增加的一处烟雾。
@export var smoke_markers: Array[Marker2D]
## 房车和蹦极动作中的后手臂绘制组，保留原场景节点顺序。
@export var back_arm_parts: Array[Node2D]
## 由目标格投影得到的后手臂表现校正量。
var back_arm_offset := Vector2.ZERO

## 依次对应 damage_sprites，由场景配置三个损伤阶段。
@export var intact_textures: Array[Texture2D]
@export var damaged_1_textures: Array[Texture2D]
@export var damaged_2_textures: Array[Texture2D]

@export var blue_eye_texture: Texture2D
@export var blue_mouth_texture: Texture2D
@export var red_eye_texture: Texture2D
@export var red_mouth_texture: Texture2D

var _damage_stage := 0
var _ball_fire := true
var _animation_offsets: Dictionary[StringName, Vector2] = {}
var _chilled := false
var _damage_flash_time := 0.0
var _damage_smoke_count := 0
var _damage_smoke: Array[ZomboniSmoke] = []

func _ready() -> void:
	set_damage_stage(_damage_stage)
	set_ball_fire(_ball_fire)
	_apply_animation_timescale()
	if not is_restoring:
		(animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback).start(&"Idle")

func _process(delta: float) -> void:
	_damage_flash_time = fmod(_damage_flash_time + delta, 0.4)
	_refresh_color_visual()

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["animation_row"] = animation_row
	data["damage_stage"] = _damage_stage
	data["ball_fire"] = _ball_fire
	data["driver"] = driver.save_visual() if driver else {}
	data["back_arm_offset"] = back_arm_offset
	data["damage_flash_time"] = _damage_flash_time
	data["damage_smoke_count"] = _damage_smoke_count
	data["damage_smoke"] = _damage_smoke.map(func(smoke: ZomboniSmoke) -> Dictionary: return smoke.save())
	var states := {}
	for branch in [&"StateMachine", &"StateMachine/Spawn", &"StateMachine/Stomp", &"StateMachine/HeadAttack"]:
		var playback := animation_tree.get("parameters/%s/playback" % branch) as AnimationNodeStateMachinePlayback
		var node := playback.get_current_node()
		var time := 0.0
		if node not in [&"", &"Start", &"End"] and (branch != &"StateMachine" or node not in [&"Spawn", &"Stomp", &"HeadAttack"]):
			time = animation_tree.get("parameters/%s/%s/%s/current_position" % [branch, node, node])
		states[branch] = {"node": node, "time": time}
	data["animation_playbacks"] = states
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = int(data.get("animation_state", AnimationState.Idle))
	animation_row = int(data.get("animation_row", 2))
	set_damage_stage(data.get("damage_stage", 0))
	set_ball_fire(data.get("ball_fire", true))
	back_arm_offset = data.get("back_arm_offset", Vector2.ZERO)
	_damage_flash_time = data.get("damage_flash_time", 0.0)
	_damage_smoke_count = data.get("damage_smoke_count", 0)
	var states: Dictionary = data.get("animation_playbacks", {})
	add_post_restore(func(_context: RestoreContext) -> void:
		animation_tree.advance(0.0)
		_restore_animation_playbacks(states)
		if driver:
			driver.restore_visual(data.get("driver", {}))
		animation_tree.advance(0.0)
		var smoke_states: Array = data.get("damage_smoke", [])
		for index in smoke_states.size():
			_create_damage_smoke(index, smoke_states[index])
	)

func _restore_animation_playbacks(states: Dictionary) -> void:
	var main: Dictionary = states[&"StateMachine"]
	var active_node := StringName(main.node)
	var branches: Array[StringName] = [&"StateMachine"]
	if active_node in [&"Spawn", &"Stomp", &"HeadAttack"]:
		branches.append(StringName("StateMachine/%s" % active_node))
	for branch in branches:
		var saved: Dictionary = states[branch]
		var node := StringName(saved.get("node", ""))
		if node in [&"", &"Start", &"End"]:
			continue
		var playback := animation_tree.get("parameters/%s/playback" % branch) as AnimationNodeStateMachinePlayback
		playback.start(node, true)
		# 外层的分行动作是状态机；只对包含 TimeSeek 的实际动画分支定位。
		if branch != &"StateMachine" or node not in [&"Spawn", &"Stomp", &"HeadAttack"]:
			animation_tree.set("parameters/%s/%s/TimeSeek/seek_request" % [branch, node], float(saved.get("time", 0.0)))
		animation_tree.advance(0.0)

## 返回嵌套分行动作当前真正播放的叶动画。
func get_current_animation_info() -> Dictionary:
	var branch := "StateMachine"
	var playback := animation_tree.get("parameters/%s/playback" % branch) as AnimationNodeStateMachinePlayback
	var state := playback.get_current_node()
	if state in [&"Spawn", &"Stomp", &"HeadAttack"]:
		branch += "/%s" % state
		playback = animation_tree.get("parameters/%s/playback" % branch) as AnimationNodeStateMachinePlayback
		state = playback.get_current_node()
	if state in [&"", &"Start", &"End"]:
		return {"anim_name": &"", "pos": 0.0, "delta": 0.0}
	return GroundTrackMotion.read_leaf(animation_tree, "%s/%s/%s" % [branch, state, state])

## 从展示状态初始化入场；后续动作仍通过状态表达式转换。
func begin_enter_visual() -> void:
	animation_state = AnimationState.Enter
	(animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback).start(&"Enter", true)
	# 首次绘制前应用入场首帧，避免保留 place() 采样的待机姿势。
	animation_tree.advance(0.0)

## 选择冰火球的发光颜色。
func set_ball_fire(value: bool) -> void:
	_ball_fire = value
	eye_glow.texture = red_eye_texture if value else blue_eye_texture
	mouth_glow.texture = red_mouth_texture if value else blue_mouth_texture

## 损伤阶段变化时更新贴图，动画只负责部件的运动和显隐。
func set_damage_stage(stage: int) -> void:
	_damage_stage = stage
	var textures := intact_textures if stage == 0 else damaged_1_textures if stage == 1 else damaged_2_textures
	for index in damage_sprites.size():
		damage_sprites[index].texture = textures[index]

## 生命组件决定损伤烟雾数量，场景锚点负责跟随头部动画。
func set_damage_smoke_count(count: int) -> void:
	_damage_smoke_count = count
	if count == 0:
		_clear_damage_smoke()
	else:
		for index in range(_damage_smoke.size(), count):
			_create_damage_smoke(index)

func _create_damage_smoke(index: int, saved_data: Dictionary = {}) -> void:
	var smoke := Global.entity_registry.create(&"zomboni_smoke") as ZomboniSmoke
	if not saved_data.is_empty():
		smoke.restore(saved_data)
	smoke_markers[index].add_child(smoke)
	smoke.position = Vector2.ZERO
	_damage_smoke.append(smoke)

func _clear_damage_smoke() -> void:
	for smoke in _damage_smoke:
		smoke.queue_free()
	_damage_smoke.clear()

## 冷色只属于外观；冻结时长和动画速度倍率由状态组件管理。
func set_chilled_visual(chilled: bool) -> void:
	_chilled = chilled
	_refresh_color_visual()

func _refresh_color_visual() -> void:
	var health := Component.get_comp(self, HealthComponent) as HealthComponent
	var flashing := health != null and health.current_health > 0 \
		and health.current_health < health.max_health / 10 and animation_state != AnimationState.Death
	var color := ChilledStatus.CHILLED_COLOR if _chilled else Color.WHITE
	if flashing:
		var pulse := 1.0 - absf(2.0 * _damage_flash_time / 0.4 - 1.0)
		var gray := lerpf(155.0, 255.0, pulse) / 255.0
		var cold := lerpf(65.0, 75.0, pulse) / 255.0
		color = Color(cold, cold, gray) if _chilled else Color(gray, gray, gray)
	# 驾驶员使用独立材质，与机甲同步着色。
	for layer: EffectLayer in [body, driver.effect_layer]:
		layer.set_blend_multiply(&"boss_chilled", color)
		if _chilled and not flashing:
			layer.set_blend_texture_add(&"boss_chilled", ChilledStatus.CHILLED_COLOR)
		else:
			layer.remove_blend_texture_add(&"boss_chilled")

## 头部受击时只请求驾驶员受伤表现。
func show_damage_visual() -> void:
	driver.animation_state = ZombossDriver.AnimationState.Damage

## 发射特效取口部实际贴图的中心，生成的球体仍使用场地行坐标。
func get_mouth_effect_position() -> Vector2:
	return mouth_glow.to_global(mouth_glow.get_rect().get_center())

## 设置房车落点对应的表现校正；格子和伤害计算不读取它。
func set_back_arm_offset(value: Vector2) -> void:
	back_arm_offset = value
	update_animation_offsets()

## 死亡表现独立于普通僵尸的灰烬或碾压流程。
func start_death_visual() -> void:
	set_damage_smoke_count(0)
	animation_state = AnimationState.Death
	driver.animation_state = ZombossDriver.AnimationState.Death
	death_started.emit()

func _apply_animation_timescale() -> void:
	super._apply_animation_timescale()
	if driver:
		driver.animation_tree.set("parameters/TimeScale/scale", get_effective_animation_timescale())

## 动作或目标变化时修正实例自己的关键帧，播放过程交给 AnimationTree。
func update_animation_offsets() -> void:
	var board := context as Board
	if board == null or animation_player == null:
		return
	for name in [&"DropRV", &"BungeeEnter", &"BungeeLeave"]:
		_offset_animation(name, back_arm_parts, back_arm_offset)
	var parts: Array[Node2D]
	match animation_state:
		AnimationState.Spawn: parts = spawn_parts
		AnimationState.Stomp: parts = stomp_parts
		AnimationState.HeadAttack: parts = head_parts
		_: return
	var prefix: String = AnimationState.keys()[animation_state]
	var offset := board.coord_3d_to_2d(board.coord_grid_to_3d(8, animation_row)) - Vector2(980.0, 138.0 + 85.0 * animation_variant_row)
	_offset_animation(StringName("%s%d" % [prefix, animation_variant_row + 1]), parts, offset, true)

func _offset_animation(name: StringName, parts: Array[Node2D], offset: Vector2, blend_edges := false) -> void:
	var delta: Vector2 = offset - _animation_offsets.get(name, Vector2.ZERO)
	if delta.is_zero_approx():
		return
	var animation := animation_player.get_animation(name)
	for part in parts:
		var track := animation.find_track(NodePath("%s:position" % get_path_to(part)), Animation.TYPE_VALUE)
		if track < 0:
			continue
		if blend_edges:
			for time in [0.2, animation.length - 0.2]:
				if animation.track_find_key(track, time, Animation.FIND_MODE_EXACT) < 0:
					animation.track_insert_key(track, time, animation.value_track_interpolate(track, time))
		for key in animation.track_get_key_count(track):
			var time := animation.track_get_key_time(track, key)
			var weight := clampf(minf(time, animation.length - time) / 0.2, 0.0, 1.0) if blend_edges else 1.0
			animation.track_set_key_value(track, key, animation.track_get_key_value(track, key) + delta * weight)
	_animation_offsets[name] = offset

# 入场结束轨道的事件入口。
func _on_enter_animation_end() -> void:
	entered.emit()

# 召唤接触轨道的事件入口。
func _on_spawn_animation_trigger() -> void:
	spawn_contact.emit()

# 踩踏接触轨道的事件入口。
func _on_stomp_animation_trigger() -> void:
	stomp_contact.emit()

# 房车落地轨道的事件入口。
func _on_rv_animation_trigger() -> void:
	rv_landed.emit()

# 蹦极释放轨道的事件入口。
func _on_bungee_animation_trigger() -> void:
	bungees_released.emit()

# 吐球成形轨道的事件入口。
func _on_spit_effect_trigger() -> void:
	if animation_state == AnimationState.HeadAttack:
		driver.animation_state = ZombossDriver.AnimationState.Drive
	spit_effect_triggered.emit()

# 吐球接触轨道的事件入口。
func _on_spit_animation_trigger() -> void:
	if animation_state == AnimationState.HeadAttack:
		driver.animation_state = ZombossDriver.AnimationState.Laugh
	spit_contact.emit()

# 非循环动作结束轨道的事件入口。
func _on_action_animation_end() -> void:
	if animation_state == AnimationState.HeadLeave and not is_restoring:
		_clear_damage_smoke()
	action_finished.emit(animation_state)

# HeadEnter 的 37% 恢复头部损伤烟雾。
func _on_head_enter_smoke() -> void:
	if placed and not is_restoring and animation_state == AnimationState.HeadEnter:
		set_damage_smoke_count(_damage_smoke_count)

# 机甲死亡结束轨道的事件入口。
func _on_death_animation_end() -> void:
	death_finished.emit()

# Enter的24%和79%由用户方法轨道调用，不在脚本中计算触发时间。
func _on_enter_animation_thump() -> void:
	enter_thump.emit()
	Global.audio_manager.play_sfx(&"gargantuar_thump")

# HeadLeave的23%由用户方法轨道调用，保持本体不读取动作组件。
func _on_head_leave_clear_cold() -> void:
	cold_clear_requested.emit()

# HeadLeave和Death的重踏音效事件；方法轨道决定具体触发位置。
func _on_animation_thump() -> void:
	Global.audio_manager.play_sfx(&"gargantuar_thump")

## 死亡末段触地震动由动画轨道决定时机。
func _on_death_shake(amplitude: Vector2) -> void:
	if not placed or is_restoring or not context is Board or animation_state != AnimationState.Death or get_current_animation_info().delta <= 0.0:
		return
	(context as Board).camera.shake(amplitude, 0.12)

func _on_boss_sound(sound: StringName) -> void:
	if placed and not is_restoring and context is Board and get_current_animation_info().delta > 0.0:
		Global.audio_manager.play_sfx(sound)
