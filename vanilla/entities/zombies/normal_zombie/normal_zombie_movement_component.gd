class_name NormalZombieMovementComponent extends ZombieGroundMovementComponent
## 普通僵尸家族的移动组件，处理根位移、攀梯、换行和泳池阶段。

## 泳池突袭从水底升起的时长（秒）
const _POOL_RISE_DURATION := 0.5

## 普通游泳时根节点相对水面的下沉深度（像素）。
var pool_sink_depth_px := 40.0

# 泳池突袭的已升起时间；负数表示不处于突袭升起阶段。
var _pool_rise_elapsed := -1.0

func _init() -> void:
	speed_range = Vector2(0.23, 0.37) * 47.0 / 80.0

func _ready() -> void:
	var zombie := get_parent() as NormalZombieBase
	if not zombie.is_restoring:
		zombie.placement_finished.connect(_start_entry_animation, CONNECT_ONE_SHOT)
	zombie.death_started.connect(_sync_pool_visuals)
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _start_entry_animation() -> void:
	var zombie := get_parent() as NormalZombieBase
	if zombie.animation_state == NormalZombieBase.AnimationState.Idle:
		resume_movement_animation()

func _process(delta: float) -> void:
	var zombie := get_parent() as NormalZombieBase
	if not enabled or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	if _pool_rise_elapsed >= 0.0:
		_update_pool_rise(delta)
		return
	# 本帧移动前的水面状态只用于边界事件和地面贴合，不跨帧保存。
	var was_in_water := is_in_water()
	_process_ground_movement(delta, was_in_water)
	_update_water(delta, was_in_water)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	pool_sink_depth_px = data.get("pool_sink_depth_px", pool_sink_depth_px)

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"pool_sink_depth_px": pool_sink_depth_px,
		"pool_rise_elapsed": _pool_rise_elapsed,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	pool_sink_depth_px = data.get("pool_sink_depth_px", pool_sink_depth_px)
	_pool_rise_elapsed = data.get("pool_rise_elapsed", -1.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		if _pool_rise_elapsed >= 0.0:
			_set_pool_rise_blocked(true)
			_update_pool_rise(0.0)
		else:
			_update_water(0.0)
		_sync_pool_visuals()
	)

## 新建实体按所在行显示泳圈；特殊出场阶段由生成方显式启动。
func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	var zombie := get_parent() as NormalZombieBase
	if zombie.is_restoring:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	zombie.set_ducky_tube_visible(board.is_water_row(board.get_nearest_row(position_comp.position_3d)))
	_sync_pool_visuals()

## 水中或尚未完成离水上升；死亡表现沿用这一阶段的水面裁剪。
func is_in_water() -> bool:
	if _pool_rise_elapsed >= 0.0:
		return true
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	# 离开泳池边界后，低于地面的高度表示离水上升尚未完成。
	return board.is_in_water(position_comp.position_3d) \
		or position_comp.position_3d.z < board.get_ground_z(position_comp.position_3d)

## 结束啃咬等表现后，根据当前水面阶段恢复移动动画。
func resume_movement_animation() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NormalZombieBase
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var depth := pool_sink_depth_px / 80.0 * zombie.visual_scale
	if _pool_rise_elapsed >= 0.0 or (board.is_in_water(position_comp.position_3d) \
			and is_equal_approx(position_comp.position_3d.z, surface - depth)):
		zombie.start_swim()
	else:
		zombie.start_walk()

## 入场后由关卡显式启动泳池突袭；读档恢复进度，不重放海草随机化或水花。
func start_pool_rise() -> void:
	_pool_rise_elapsed = 0.0
	var zombie := get_parent() as NormalZombieBase
	zombie.show_pool_rise_seaweed()
	zombie.start_swim()
	_set_pool_rise_blocked(true)
	_sync_pool_visuals()
	_update_pool_rise(0.0)
	_spawn_pool_splash()

## 按各分支自身的平均根位移速度和视觉缩放，同步行走与游泳动画倍率。
func _update_animation_speed() -> void:
	var character := get_parent() as Character
	var branches := {&"walk_1": "Walk/Walk_1", &"walk_2": "Walk/Walk_2", &"swim": "Swim"}
	for animation_name in branches:
		var base_speed := _get_animation_ground_speed(animation_name)
		if base_speed <= 0.0:
			continue
		var state_path: String = branches[animation_name]
		character.animation_tree.set("parameters/StateMachine/%s/TimeScale/scale" % state_path,
			speed / base_speed / root_motion_animation_scale)

## 消费行走动画根位移，并推进换行、攀梯与横向位置。
func _process_ground_movement(delta: float, was_in_water: bool) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NormalZombieBase
	_update_row_change(delta)
	var info := zombie.get_current_animation_info()
	if info.anim_name not in ["walk_1", "walk_2", "swim"]:
		return
	var ground_offset_2d := zombie.sample_ground_motion([&"walk_1", &"walk_2", &"swim"], zombie.ground_node)
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(ground_offset_2d)
	if _ladder_phase == LadderPhase.None:
		if not was_in_water and not board.is_in_water(position_comp.position_3d):
			position_comp.snap_to_ground()
	else:
		_update_ladder_motion(delta, position_comp, zombie.direction)
	if zombie.faction == Character.Faction.Plant and position_comp.position_3d.x > board.get_grid_right_boundary():
		zombie.queue_free()

# 按指定速度靠近目标行，抵达后结束换行。
func _update_row_change(delta: float) -> void:
	if not is_changing_row():
		return
	var zombie := get_parent() as NormalZombieBase
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	_advance_row_change(delta, position_comp)

# 推进入水和离水高度过渡，并同步动画、攻击限制与裁剪。
func _update_water(delta: float, was_in_water: bool = true) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NormalZombieBase
	if _ladder_phase != LadderPhase.None:
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var in_water := board.is_in_water(position_comp.position_3d)
	if delta > 0.0 and not zombie.is_restoring and in_water and not was_in_water:
		_spawn_pool_splash()
		Global.audio_manager.play_sfx(&"zombie_splash")
	if not is_in_water():
		position_comp.calc_position_2d()
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var depth := pool_sink_depth_px / 80.0 * zombie.visual_scale
	var target_z := surface - depth if in_water else board.get_ground_z(position_comp.position_3d)
	position_comp.position_3d.z = move_toward(position_comp.position_3d.z, target_z, depth / 0.4 * delta)
	var arrived := is_equal_approx(position_comp.position_3d.z, target_z)
	var animation := NormalZombieBase.AnimationState.Swim if in_water and arrived else NormalZombieBase.AnimationState.Walk
	if zombie.animation_state in [NormalZombieBase.AnimationState.Walk, NormalZombieBase.AnimationState.Swim] \
			and zombie.animation_state != animation:
		resume_movement_animation()
	if not arrived:
		zombie.add_tag(&"entering_pool")
	else:
		zombie.remove_tag(&"entering_pool")
	_apply_water_clip(position_comp, surface)

## 同步水面投影、碰撞裁剪和本体表现。
func _apply_water_clip(position_comp: Position3DComponent, surface: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NormalZombieBase
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	position_comp.shadow_surface_z = surface
	position_comp.calc_position_2d()
	if is_in_water():
		geometry_comp.clip_bottom(surface - position_comp.position_3d.z)
		var water_position := position_comp.position_3d
		water_position.z = surface
		zombie.set_water_visual(board.coord_3d_to_2d(water_position).y)
	else:
		geometry_comp.clear_clip()
		zombie.set_water_visual(NAN)

## 阶段变化时切换部件裁剪豁免，不覆盖动画控制的腿部显隐。
func _sync_pool_visuals() -> void:
	var zombie := get_parent() as NormalZombieBase
	var alive := GameplayQuery.is_alive(zombie)
	var rising := _pool_rise_elapsed >= 0.0
	for node in zombie.pool_rise_clip_nodes:
		var excluded := not rising and (alive or node != zombie.ducky_tube_node)
		zombie.body.set_clip_excluded(node, excluded)
	if not alive and is_in_water():
		zombie.set_water_visual(zombie.global_position.y + zombie.get_water_clip_offset_y())

## 推进突袭升起高度；完成后解除攻击和碰撞限制。
func _update_pool_rise(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NormalZombieBase
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var surface := board.get_water_surface_z(position_comp.position_3d)
	_pool_rise_elapsed = minf(_pool_rise_elapsed + delta, _POOL_RISE_DURATION)
	position_comp.position_3d.z = lerpf(surface - 150.0 / 80.0 * absf(zombie.body.scale.y),
		surface - pool_sink_depth_px / 80.0 * zombie.visual_scale, _pool_rise_elapsed / _POOL_RISE_DURATION)
	if _pool_rise_elapsed >= _POOL_RISE_DURATION:
		_pool_rise_elapsed = -1.0
		_set_pool_rise_blocked(false)
		_sync_pool_visuals()
	_apply_water_clip(position_comp, surface)

## 突袭升起期间阻止攻击和碰撞；结束时只解除本阶段的阻塞。
func _set_pool_rise_blocked(blocked: bool) -> void:
	var zombie := get_parent() as NormalZombieBase
	for child in zombie.get_children():
		if child is AttackComponent or child is GeometryComponent:
			(child as Component).set_blocked(&"pool_rising", blocked)
	if blocked:
		zombie.add_tag(&"entering_pool")
	else:
		zombie.remove_tag(&"entering_pool")

## 在当前水面位置生成涟漪、水花和水滴。
func _spawn_pool_splash() -> void:
	var zombie := get_parent() as Zombie
	var board := (get_parent() as Entity).context as Board
	var point := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_water_surface_z(point)
	var water_position := board.coord_3d_to_2d(point)
	var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
	splash.configure(Vector2(0.8, 0.8), zombie.z_index + 1)
	board.add_effect(splash, water_position)
	var drops := Global.entity_registry.create(&"planting_pool_particle", &"classic") as Node2D
	drops.z_as_relative = false
	drops.z_index = zombie.z_index + 1
	board.add_effect(drops, water_position)
