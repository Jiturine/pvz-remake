class_name JalapenoComponent extends Component
## 管理火爆辣椒的引信、整行爆炸伤害、表现效果。

## 整行火焰的数量。
const ROW_FLAME_COUNT := 12

## 行首火焰的停留时间(秒)。
const FLAME_HOLD_START := 0.5

## 行尾火焰的停留时间(秒)，沿行线性增加。
const FLAME_HOLD_END := 1.0

## 火焰结束动画的播放倍率。
const FLAME_DONE_TIME_SCALE := 15.0 / 12.0

## 行首火焰的三维 X 坐标。
const FLAME_X_MIN := -70.0 / 80.0

## 行尾火焰的三维 X 坐标。
const FLAME_X_MAX := 680.0 / 80.0

## 整行伤害查询在棋盘左右两端额外延伸的距离(格)。
const ROW_QUERY_MARGIN := 1.0

## 整行攻击范围 Gizmo 的显示颜色。
const ROW_GIZMO_COLOR := Color(1.0, 0.25, 0.0)

## 从开始引爆到造成伤害的时间(秒)。
var fuse_duration := 1.0

## 爆炸造成的灰烬伤害。
var damage := 1800

## 当前引信的剩余时间，单位为秒。
var fuse_time_left := 1.0

## 引信开始后的累计时间，用于生成可恢复的抖动轨迹。
var elapsed := 0.0

## 当前实例的抖动相位，避免所有火爆辣椒使用相同轨迹。
var jitter_phase := 0.0

## 是否已经启动引信。
var started := false

## 是否已经执行爆炸，防止同一帧重复触发。
var exploded := false

# 在 GizmoManager 中注册的整行攻击范围标识。
var _gizmo_id := -1

func _ready() -> void:
	if jitter_phase == 0.0:
		jitter_phase = randf_range(0.01, TAU)

func _process(delta: float) -> void:
	var jalapeno := get_parent() as Jalapeno
	if not enabled or not jalapeno.placed or exploded:
		return
	if not started:
		started = true
		jalapeno.animation_state = Jalapeno.AnimationState.Explode
		Global.audio_manager.play_sfx(&"reverse_explosion")
	elapsed += delta
	_apply_jitter()
	fuse_time_left = maxf(fuse_time_left - delta, 0.0)
	if fuse_time_left <= 0.0:
		_explode()

## 使用实体定义中的数据初始化引信时长和爆炸伤害。
func initialize(data: Dictionary) -> void:
	fuse_duration = data.get("fuse_duration", fuse_duration)
	damage = data.get("damage", damage)
	fuse_time_left = fuse_duration

func save() -> Dictionary:
	return {
		"fuse_duration": fuse_duration,
		"fuse_time_left": fuse_time_left,
		"damage": damage,
		"elapsed": elapsed,
		"jitter_phase": jitter_phase,
		"started": started,
	}

func restore(data: Dictionary) -> void:
	fuse_duration = data.get("fuse_duration", fuse_duration)
	damage = data.get("damage", damage)
	fuse_time_left = data.get("fuse_time_left", fuse_time_left)
	elapsed = data.get("elapsed", elapsed)
	jitter_phase = data.get("jitter_phase", jitter_phase)
	started = data.get("started", started)
	_apply_jitter()

## 实体进入场地时注册整行攻击范围 Gizmo。
func enter_context(_context: Node) -> void:
	if _gizmo_id != -1:
		return
	_gizmo_id = Global.gizmo_manager.add_box(
		self, _row_center, _row_half_extents,
		ROW_GIZMO_COLOR, &"attack",
	)

## 实体退出场地时注销整行攻击范围 Gizmo。
func exit_context() -> void:
	if _gizmo_id != -1:
		Global.gizmo_manager.remove(_gizmo_id)
		_gizmo_id = -1

## 立即引爆已经种入场地的火爆辣椒。
## 供碾压等外部机制调用；重复调用或组件被禁用时不会再次爆炸。
func explode_immediately() -> void:
	var jalapeno := get_parent() as Jalapeno
	if enabled and jalapeno.placed and not exploded:
		_explode()

# 根据累计时间计算确定性的抖动偏移。
func _apply_jitter() -> void:
	(get_parent() as Jalapeno).body.position = Vector2(
		sin(elapsed * 91.0 + jitter_phase),
		cos(elapsed * 113.0 + jitter_phase * 1.7),
	)

# 结算整行伤害、解除寒冷状态、生成火焰并融化冰道，最后清理实体。
func _explode() -> void:
	var board := (get_parent() as Entity).context as Board
	exploded = true
	var jalapeno := get_parent() as Jalapeno
	var origin_comp := Component.require_comp(jalapeno, Position3DComponent) as Position3DComponent
	var row := board.get_nearest_row(origin_comp.position_3d)
	for target in _find_targets():
		var statuses_comp := Component.get_comp(target, StatusComponent) as StatusComponent
		if statuses_comp:
			statuses_comp.remove_status(&"vanilla:frozen")
			statuses_comp.remove_status(&"vanilla:chilled")
		(Component.require_comp(target, HealthComponent) as HealthComponent).take_damage(
			damage, {"source": jalapeno, "damage_type": &"ash"},
		)
	for entity in board.get_entities(&"board_object"):
		if not entity is ZombossBall or (entity as ZombossBall).type != ZombossBall.Type.Ice:
			continue
		var ball_position_comp := Component.require_comp(entity, Position3DComponent) as Position3DComponent
		if board.get_nearest_row(ball_position_comp.position_3d) == row:
			(Component.require_comp(entity, ZombossBallMovementComponent) as ZombossBallMovementComponent).destroy()
	_spawn_row_fire()
	var position_comp := Component.require_comp(jalapeno, Position3DComponent) as Position3DComponent
	var ice_road := board.get_ice_road(
		board.get_nearest_row(position_comp.position_3d),
	)
	if ice_road:
		# 原版 BurnRow 后把本行 mIceTimer 压到 20 tick，而不是立即删除冰道。
		ice_road.melt()
	Global.audio_manager.play_sfx(&"jalapeno")
	Global.audio_manager.play_sfx(&"juicy")
	board.camera.shake(Vector2(3.0, -4.0), 0.12)
	board.remove_plant_entity(jalapeno)
	jalapeno.queue_free()

# 查询整行攻击范围内可受到伤害的敌方角色，同一角色只返回一次。
func _find_targets() -> Array[Character]:
	var board := (get_parent() as Entity).context as Board
	var jalapeno := get_parent() as Jalapeno
	var shape := BoxShape3D.new()
	shape.size = _row_box().bounds.size
	var result: Array[Character] = []
	var seen := {}
	for geometry_comp in board.intersect(shape, _row_center()):
		var target := geometry_comp.get_parent() as Character
		if not target or seen.has(target) or target.faction == jalapeno.faction:
			continue
		if GameplayQuery.is_alive(target):
			seen[target] = true
			result.append(target)
	return result

# 沿所在行铺开火焰，并根据位置配置各火焰的停留时间。
func _spawn_row_fire() -> void:
	var jalapeno := get_parent() as Jalapeno
	var position_comp := Component.require_comp(jalapeno, Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	for index in ROW_FLAME_COUNT:
		var progress := float(index) / float(ROW_FLAME_COUNT - 1)
		var fire := Global.entity_registry.create(&"fire") as Fire
		fire.initial_flame_progress = 0.0
		fire.flame_hold_duration = lerpf(FLAME_HOLD_START, FLAME_HOLD_END, progress)
		fire.flame_time_scale = randf_range(0.7, 1.3)
		fire.done_time_scale = FLAME_DONE_TIME_SCALE
		var visual_scale := randf_range(0.9, 1.1)
		fire.scale = Vector2(visual_scale * (-1.0 if randi() % 2 else 1.0), 1.0)
		var flame_position_3d := Vector3(
			lerpf(FLAME_X_MIN, FLAME_X_MAX, progress),
			position_comp.position_3d.y,
			0.0,
		)
		flame_position_3d.z = board.get_ground_z(flame_position_3d)
		board.add_effect(fire, board.coord_3d_to_2d(flame_position_3d) + Vector2(0.0, -10.0))

# 返回 Gizmo 和伤害查询使用的整行范围中心。
func _row_center() -> Vector3:
	return _row_box().get_center()

# 返回 Gizmo 使用的整行范围半尺寸。
func _row_half_extents() -> Vector3:
	return _row_box().get_half_extents()

# 返回覆盖所在行的三维攻击范围。
func _row_box() -> BoxRange3D:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	return BoxRange3D.from_axis_ranges(
		-ROW_QUERY_MARGIN, board.get_grid_right_boundary() + ROW_QUERY_MARGIN,
		position_comp.position_3d.y - 0.4, position_comp.position_3d.y + 0.4,
		-1.0, 3.0,
	)
