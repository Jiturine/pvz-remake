@abstract class_name ZombieGroundMovementComponent extends MovementComponent
## 地面僵尸移动基类组件

enum LadderPhase {
	None,
	Climbing,
	Falling
}

## 梯子最高抬升高度（格）
const LADDER_TOP_HEIGHT := 90.0 / 80.0

## 攀爬速度（格/秒）
const LADDER_CLIMB_SPEED := 0.8 * 100.0 / 80.0

## 下落速度（格/秒）
const LADDER_FALL_SPEED := 1.0 * 100.0 / 80.0

## 攀梯时对慢速僵尸额外施加的直接前进速度（格/秒）
const _LADDER_EXTRA_FORWARD_SPEED := 0.5 * 100.0 / 80.0

## 攀梯时是否需要额外施加前进速度的速度阈值
const _LADDER_SLOW_SPEED_THRESHOLD := 0.5 * 47.0 / 80.0

## 基础速度范围（格/秒）
var speed_range := Vector2.ZERO

## 当前基础移动速度（格/秒）
var speed := -1.0:
	set(value):
		speed = value
		if speed >= 0.0 and get_parent() != null:
			_update_animation_speed()

## 身体视觉对根位移轨道的缩放
var root_motion_animation_scale := 1.0:
	set(value):
		root_motion_animation_scale = maxf(value, 0.01)
		if speed >= 0.0 and get_parent() != null:
			_update_animation_speed()

var _ladder_phase := LadderPhase.None
var _ladder_height := 0.0
var _ladder_coord := Vector2i(-1, -1)
var _last_ladder_coord := Vector2i(-1, -1)

# 受迫换行状态
var _target_row := -1
var _row_change_speed := 0.0

func save() -> Dictionary:
	return {
		"speed": speed,
		"speed_range": speed_range,
		"root_motion_animation_scale": root_motion_animation_scale,
		"ladder_phase": _ladder_phase,
		"ladder_height": _ladder_height,
		"ladder_coord": _ladder_coord,
		"last_ladder_coord": _last_ladder_coord,
		"target_row": _target_row,
		"row_change_speed": _row_change_speed,
	}

func restore(data: Dictionary) -> void:
	speed_range = data.get("speed_range", speed_range)
	root_motion_animation_scale = data.get("root_motion_animation_scale", root_motion_animation_scale)
	speed = data.get("speed", -1.0)
	_ladder_phase = data.get("ladder_phase", LadderPhase.None)
	_ladder_height = data.get("ladder_height", 0.0)
	_ladder_coord = data.get("ladder_coord", Vector2i(-1, -1))
	_last_ladder_coord = data.get("last_ladder_coord", Vector2i(-1, -1))
	_target_row = data.get("target_row", -1)
	_row_change_speed = data.get("row_change_speed", 0.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		if _ladder_phase != LadderPhase.None:
			(get_parent() as Zombie).add_tag(&"off_ground")
		_sync_ladder_attack_blocked()
	)

## 覆盖基础速度范围；各子类提供自己的默认值。
func initialize(data: Dictionary) -> void:
	speed_range = data.get("speed_range", speed_range)

## 记录需要攀爬的梯子格
func yield_to_ladder(target: Character) -> bool:
	if not target is Plant:
		return false
	var board := (get_parent() as Entity).context as Board
	var coord: Variant = board.find_plant_grid_coord(target as Plant)
	if coord == null or board.get_ladder_at(coord) == null:
		return false
	begin_ladder_climb(coord)
	return true

## 按指定速度向相邻的可通行行换行
func move_to_adjacent_row(row_speed: float) -> void:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var candidates := board.get_adjacent_ground_rows(board.get_nearest_row(position_comp.position_3d))
	if not candidates.is_empty():
		move_to_row(candidates.pick_random(), row_speed)

func begin_ladder_climb(coord: Vector2i) -> void:
	if _ladder_phase != LadderPhase.None or coord == _last_ladder_coord:
		return
	_ladder_phase = LadderPhase.Climbing
	_ladder_height = 0.0
	_ladder_coord = coord
	_last_ladder_coord = coord
	(get_parent() as Zombie).add_tag(&"off_ground")
	_sync_ladder_attack_blocked()

func _sync_ladder_attack_blocked() -> void:
	var attack_comp := Component.get_comp(get_parent(), AttackComponent) as AttackComponent
	if attack_comp == null:
		return
	var climbing := _ladder_phase != LadderPhase.None
	attack_comp.set_blocked(&"ladder_climb", climbing)
	if climbing and attack_comp is ZombieBiteAttackComponent:
		(attack_comp as ZombieBiteAttackComponent).stop_biting()

## 开始以指定速度移动到目标行
func move_to_row(row: int, row_speed: float) -> void:
	_target_row = row
	_row_change_speed = row_speed

## 当前是否正在执行受迫换行
func is_changing_row() -> bool:
	return _target_row >= 0

# 推进行坐标
func _advance_row_change(delta: float, position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var target_y := board.coord_grid_to_3d(0, _target_row).y
	position_comp.position_3d.y = move_toward(position_comp.position_3d.y, target_y, _row_change_speed * delta)
	if is_equal_approx(position_comp.position_3d.y, target_y):
		_target_row = -1
		_row_change_speed = 0.0

# 根据当前 speed 同步移动动画倍率；固定动画步速的子类沿用空实现。
func _update_animation_speed() -> void:
	pass

# 只为尚未初始化的实例选择速度；读档与运行期修改保留已有值。
func _initialize_speed() -> void:
	if speed < 0.0:
		speed = _sample_speed(speed_range)

# 固定区间直接取值，不消耗随机数。
func _sample_speed(speed_limits: Vector2) -> float:
	if speed_limits.x == speed_limits.y:
		return speed_limits.x
	return randf_range(speed_limits.x, speed_limits.y)

# 读取指定动画在倍率为 1 时的平均根位移速度（格/秒）。
# 动画选择与 AnimationTree 路径由具体移动组件决定，不参与存档。
func _get_animation_ground_speed(animation_name: StringName) -> float:
	var animation := (get_parent() as Character).animation_player.get_animation(animation_name)
	if animation == null or animation.length <= 0.0:
		return 0.0
	var track := animation.find_track("Body/BodyCorrect/_ground:position", Animation.TYPE_VALUE)
	if track < 0 or animation.track_get_key_count(track) < 2:
		return 0.0
	var first: Vector2 = animation.track_get_key_value(track, 0)
	var last: Vector2 = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)
	return (last.x - first.x) / animation.length / 80.0

# 只推进攀梯和落下过程；普通贴地和水中高度由子类管理。
func _update_ladder_motion(delta: float, position_comp: Position3DComponent, direction: int) -> void:
	var board := (get_parent() as Entity).context as Board
	if _ladder_phase == LadderPhase.None:
		return
	var ground := board.get_ground_z(position_comp.position_3d)
	if _ladder_phase == LadderPhase.Climbing:
		if board.get_ladder_at(_ladder_coord) == null:
			_ladder_phase = LadderPhase.Falling
		else:
			_ladder_height = minf(_ladder_height + LADDER_CLIMB_SPEED * delta, LADDER_TOP_HEIGHT)
			if speed < _LADDER_SLOW_SPEED_THRESHOLD:
				position_comp.position_3d.x += _LADDER_EXTRA_FORWARD_SPEED * delta * direction
			if _ladder_height >= LADDER_TOP_HEIGHT:
				_ladder_phase = LadderPhase.Falling
	else:
		_ladder_height = maxf(_ladder_height - LADDER_FALL_SPEED * delta, 0.0)
		if _ladder_height <= 0.0:
			_ladder_phase = LadderPhase.None
			_ladder_coord = Vector2i(-1, -1)
			(get_parent() as Zombie).remove_tag(&"off_ground")
			_sync_ladder_attack_blocked()
	position_comp.position_3d.z = ground + _ladder_height
	position_comp.shadow_surface_z = ground
	position_comp.calc_position_2d()
