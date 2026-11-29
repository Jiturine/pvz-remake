class_name ZombossBallMovementComponent extends MovementComponent
## 僵王冰火球的滚动组件。

# 距下一次轨迹生成的秒数；负数表示尚未安排。
var _trail_time_left := -1.0

# 可保存的轨迹随机序列。
var _rng := RandomNumberGenerator.new()

# 球心接触清洁车触发宽度即摧毁；高度不参与这项同路判定。
var _cleaner_query_shape := BoxShape3D.new()

func _ready() -> void:
	var ball := get_parent() as ZombossBall
	if not ball.is_restoring:
		_rng.seed = randi()

func _process(delta: float) -> void:
	if not enabled:
		return
	var ball := get_parent() as ZombossBall
	if ball.animation_state != ZombossBall.AnimationState.Roll:
		return
	var position_comp := Component.require_comp(ball, Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var offset := ball.sample_ground_motion()
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(offset)
	position_comp.snap_to_ground()
	position_comp.calc_position_2d()
	var row := board.get_nearest_row(position_comp.position_3d)
	var column := floori(position_comp.position_3d.x)
	for event_time in advance_trail(delta):
		var trail = Global.entity_registry.create(&"boss_fireball_trail" if ball.type == ZombossBall.Type.Fire else &"boss_iceball_trail")
		trail.owner_ball_id = ball.ensure_persistent_id()
		trail.z_index = ball.z_index
		# 同帧多个事件沿本帧轨迹分布，避免低帧率时全部堆在终点。
		var point := position_comp.position_3d
		var offset_x := offset * (1.0 - event_time / maxf(delta, 0.000001)) + _rng.randf_range(0.0, 20.0)
		point.x += board.coord_2d_x_to_3d_x(offset_x)
		point.z = board.get_ground_z(point)
		var visual_offset := ball.trail_marker.global_position - ball.global_position
		var world_position := board.coord_3d_to_2d(point) + visual_offset + Vector2(0.0, _rng.randf_range(-50.0, 0.0))
		board.add_effect(trail, world_position)
	if column >= 0 and column < board.get_grid_columns():
		for plant in board.get_plants_at(Vector2i(column, row)).duplicate():
			(Component.require_comp(plant, HealthComponent) as HealthComponent).squish(ball)
	_cleaner_query_shape.size = Vector3(0.01, 1.0, 200.0)
	var cleaner_query_center := Vector3(position_comp.position_3d.x, position_comp.position_3d.y, 0.0)
	for geometry_comp in board.intersect(_cleaner_query_shape, cleaner_query_center):
		var entity := geometry_comp.get_parent() as Entity
		if not entity is RoofCleaner:
			continue
		var cleaner_position_comp := Component.require_comp(entity, Position3DComponent) as Position3DComponent
		if board.get_nearest_row(cleaner_position_comp.position_3d) == row and absf(cleaner_position_comp.position_3d.x - position_comp.position_3d.x) <= (entity as RoofCleaner).trigger_box.get_half_extents().x:
			entity.queue_free()
	if position_comp.position_3d.x < -2.0:
		ball.queue_free()

## 返回本帧内的实际发射时刻，仅为真实事件循环，不补跑空抽样。
func advance_trail(delta: float) -> Array[float]:
	var events: Array[float] = []
	if _trail_time_left < 0.0:
		_trail_time_left = _sample_trail_interval()
	_trail_time_left -= delta
	while _trail_time_left <= 0.0:
		events.append(delta + _trail_time_left)
		_trail_time_left += _sample_trail_interval()
	return events


# 直接抽取几何分布等待时间，等价于原版每厘秒10%成功率的间隔分布。
func _sample_trail_interval() -> float:
	return (floorf(log(maxf(1.0 - _rng.randf(), 0.0000001)) / log(0.9)) + 1.0) * 0.01


## 保存轨迹随机序列和距下次发射的秒数。
func save() -> Dictionary:
	return {"trail_time_left": _trail_time_left, "rng_seed": _rng.seed, "rng_state": _rng.state}

## 恢复轨迹生成状态；根位移直接读取本帧动画，不需要坐标基准。
func restore(data: Dictionary) -> void:
	_trail_time_left = float(data.get("trail_time_left", -1.0))
	_rng.seed = data.get("rng_seed", 0)
	_rng.state = data.get("rng_state", _rng.state)

## 播放消除效果并移除球体。
func destroy() -> void:
	var ball := get_parent() as ZombossBall
	if ball.is_queued_for_deletion():
		return
	play_destroy_effect()
	ball.queue_free()

## 冰火球消除时的专用效果；不借用樱桃炸弹粒子。
func play_destroy_effect() -> void:
	var board := (get_parent() as Entity).context as Board
	var ball := get_parent() as ZombossBall
	if ball.type == ZombossBall.Type.Fire:
		for index in 6:
			var angle := TAU * index / 6.0 + PI / 2.0
			var fire := Global.entity_registry.create(&"fire") as Fire
			fire.initial_flame_progress = 0.2
			fire.flame_time_scale = randf_range(20.0, 25.0) / 12.0
			fire.done_time_scale = fire.flame_time_scale
			var offset := Vector2(sin(angle), cos(angle)) * 60.0
			board.add_effect(fire, ball.destroy_effect_marker.global_position + offset)
	else:
		var effect := Global.entity_registry.create(&"boss_iceball_death") as BossIceballDeath
		board.add_effect(effect, ball.destroy_effect_marker.global_position)
	for entity in board.get_entities(&"effect"):
		if entity is BossFireballTrail and (entity as BossFireballTrail).owner_ball_id == ball.ensure_persistent_id():
			entity.queue_free()
		elif entity is BossIceballTrail and (entity as BossIceballTrail).owner_ball_id == ball.ensure_persistent_id():
			entity.queue_free()
