class_name CactusAttackComponent extends AttackComponent
## 仙人掌独立攻击组件；存在只能高位命中的目标时持续高射，否则使用低位。

## 攻击间隔范围(秒)
var attack_cd_range: Vector2 = Vector2(1.36, 1.5)

# 用户指定的低、高位出膛高度，按每格高度 80px 换算。
const LOW_SHOT_HEIGHT := 36.0 / 80.0

const HIGH_SHOT_HEIGHT := 107.0 / 80.0

## 射击方向
var shoot_direction: Vector3 = Vector3(1, 0, 0)

## 前方低位索敌盒体；Y、Z 厚度在装配实际尖刺后更新。
var query_box := BoxRange3D.from_center_half_extents(
	Vector3(50.0, 0.0, LOW_SHOT_HEIGHT), Vector3(50.0, 0.2, 0.2),
)

## 发射子弹的飞行速度(格/秒)
var projectile_speed: float = 4.1625 # 3.33 * 100 / 80

var attack_cd_timer: Timer

# 防止 start_attack 被重复调用
var _attack_started: bool = false

# 动画已请求但方法轨道尚未生成子弹。
var _pending_animation_shot: bool = false

# 用于 PhysicsServer3D intersect_shape 查询的 BoxShape3D（覆盖同排前方）
var _row_query_shape: BoxShape3D

var _high_query_shape: BoxShape3D

func _ready() -> void:
	attack_cd_timer = Timer.new()
	attack_cd_timer.name = "projectileAttackCdTimer"
	attack_cd_timer.one_shot = true
	attack_cd_timer.timeout.connect(_on_cd_timer_timeout)
	add_child(attack_cd_timer)

	var cactus := get_parent() as Cactus
	cactus.animation_shoot.connect(_on_animation_shoot)
	cactus.animation_rise_finished.connect(request_immediate_attack)
	cactus.animation_lower_finished.connect(request_immediate_attack)

	# 从实际尖刺装配读取碰撞厚度，检测范围不再覆盖无关的整段高度。
	var spike := Global.entity_registry.create(&"spike", &"classic")
	var diameter := (Component.require_comp(spike, SphereGeometryComponent) as SphereGeometryComponent).radius * 2.0
	spike.free()
	query_box = BoxRange3D.from_center_half_extents(
		query_box.get_center(),
		Vector3(100.0, diameter, diameter) * 0.5,
	)
	_row_query_shape = BoxShape3D.new()
	_row_query_shape.size = query_box.bounds.size
	_high_query_shape = BoxShape3D.new()
	_high_query_shape.size = query_box.bounds.size
	if enabled and not (get_parent() as Entity).is_restoring:
		start_attack()

func _process(_delta: float) -> void:
	if not enabled or not (get_parent() as Cactus).placed:
		return
	var cactus := get_parent() as Cactus
	var high_target := has_high_target_ahead()
	if cactus.animation_state == Cactus.AnimationState.Idle and high_target:
		Global.audio_manager.play_sfx(&"plantgrow")
		cactus.start_rise()
	elif cactus.animation_state == Cactus.AnimationState.IdleHigh and not high_target:
		cactus.start_lower()

func _on_enabled() -> void:
	if attack_cd_timer == null:
		return
	if not _attack_started:
		start_attack()
	elif attack_cd_timer.is_stopped():
		attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _on_disabled() -> void:
	if attack_cd_timer:
		attack_cd_timer.stop()

func initialize(data: Dictionary) -> void:
	super(data)
	attack_cd_range = data.get("attack_interval", attack_cd_range)
	shoot_direction = data.get("shoot_direction", shoot_direction)
	projectile_speed = data.get("projectile_speed", projectile_speed)

func save() -> Dictionary:
	var data := super.save()
	data["_attack_started"] = _attack_started
	data["shoot_direction"] = shoot_direction
	data["projectile_speed"] = projectile_speed
	data["attack_cd_range"] = attack_cd_range
	data["attack_cd_remaining"] = attack_cd_timer.time_left
	data["attack_timer_running"] = not attack_cd_timer.is_stopped()
	data["pending_animation_shot"] = _pending_animation_shot
	return data

func restore(data: Dictionary):
	super.restore(data)
	_attack_started = data.get("_attack_started", false)
	shoot_direction = data["shoot_direction"]
	projectile_speed = data["projectile_speed"]
	attack_cd_range = data["attack_cd_range"]
	var timer_remaining: float = data.get("attack_cd_remaining", 0.0)
	var timer_running: bool = data.get("attack_timer_running", _attack_started)
	_pending_animation_shot = data.get("pending_animation_shot", false)
	add_post_restore(func(_context: RestoreContext) -> void:
		if not enabled or not _attack_started:
			return
		if timer_running and timer_remaining > 0.0:
			attack_cd_timer.start(timer_remaining)
		else:
			attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))
	)

func start_attack() -> void:
	if _attack_started or not enabled:
		return
	_attack_started = true

	attack_cd_timer.start(randf_range(0.0, attack_cd_range.y))

func update_speed(speed_product: float) -> void:
	if speed_product == 0.0:
		attack_cd_timer.paused = true
		return
	if not attack_cd_timer.is_stopped():
		if speed_product == 0.0:
			attack_cd_timer.paused = true
		else:
			attack_cd_timer.paused = false
			attack_cd_timer.start(attack_cd_timer.time_left / speed_product)
	attack_cd_timer.wait_time = randf_range(attack_cd_range.x, attack_cd_range.y) / speed_product

func _on_cd_timer_timeout() -> void:
	if not enabled or not _attack_started:
		return
	var cactus := get_parent() as Cactus
	# 只有高位专属目标全部消失后才缩回，不受其他低位目标影响。
	if cactus.animation_state == Cactus.AnimationState.IdleHigh \
			and not has_high_target_ahead():
		cactus.start_lower()
		attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))
		return
	if _has_target_ahead():
		_pending_animation_shot = true
		cactus.play_shoot_animation()
	attack_cd_timer.start(randf_range(attack_cd_range.x, attack_cd_range.y))

func _has_target_ahead() -> bool:
	match (get_parent() as Cactus).animation_state:
		Cactus.AnimationState.IdleHigh, Cactus.AnimationState.ShootingHigh:
			return has_high_target_ahead()
		Cactus.AnimationState.Idle, Cactus.AnimationState.Shooting:
			return _has_target_in_shape(_row_query_shape, query_box.get_center())
	return false

func _is_attackable_target(target: Character, allow_airborne := false) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == (get_parent() as Character).faction:
		return false
	if target.has_tag(&"untargetable"):
		return false
	if not allow_airborne and target.has_tag(&"airborne"):
		return false
	if target.has_tag(&"off_ground"):
		return false
	var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
	var candidate_board := target.context as Board
	if candidate_position_comp != null and candidate_board != null \
			and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
		return false
	return true

# 射击动画中子弹出膛瞬间
func _on_animation_shoot() -> void:
	if not enabled or not _pending_animation_shot:
		return
	_pending_animation_shot = false
	_shoot()

func _shoot() -> void:
	Global.audio_manager.play_sfx(&"throw")
	var board := (get_parent() as Entity).context as Board
	var projectile_marker := (get_parent() as Cactus).projectile_marker
	var projectile := Global.entity_registry.create("spike", &"classic") as Projectile
	projectile.damage = attack_damage
	projectile.faction = (get_parent() as Character).faction

	# 子弹继承植物的 board（Frontyard），用于 3D→2D 转换
	var plant_pos_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var projectile_pos_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent

	# marker 相对于植物的 2D 偏移，除以常数转为 3D 单位
	var offset_2d := projectile_marker.global_position - (get_parent() as Node2D).global_position
	var offset_3d := board.coord_2d_to_3d_in_xoz(offset_2d)
	projectile_pos_comp.position_3d = plant_pos_comp.position_3d + offset_3d
	projectile_pos_comp.calc_position_2d()

	var movement_comp := Component.require_comp(projectile, FlyMovementComponent) as FlyMovementComponent
	var actual_shoot_direction := shoot_direction
	actual_shoot_direction = (get_parent() as Character).transform_local_offset(actual_shoot_direction)
	movement_comp.direction = actual_shoot_direction
	movement_comp.speed = projectile_speed

	board.add_entity(projectile)

func has_high_target_ahead() -> bool:
	var low_targets := _get_targets_in_shape(_row_query_shape, query_box.get_center())
	var high_targets := _get_targets_in_shape(_high_query_shape, Vector3(
		query_box.get_center().x, query_box.get_center().y,
		HIGH_SHOT_HEIGHT,
	))
	for target in high_targets:
		if target not in low_targets:
			return true
	return false

func _has_target_in_shape(query_shape: Shape3D, local_offset: Vector3) -> bool:
	return not _get_targets_in_shape(query_shape, local_offset).is_empty()

func _get_targets_in_shape(query_shape: Shape3D, local_offset: Vector3) -> Array[Character]:
	var targets: Array[Character] = []
	var board := (get_parent() as Entity).context as Board
	var cactus := get_parent() as Cactus
	var position_comp := Component.require_comp(cactus, Position3DComponent) as Position3DComponent
	var high := query_shape == _high_query_shape
	var height := HIGH_SHOT_HEIGHT if high else LOW_SHOT_HEIGHT
	var start := position_comp.position_3d + cactus.transform_local_offset(Vector3(0, local_offset.y, height))
	var direction := cactus.transform_local_offset(Vector3.RIGHT).x
	var boundary := board.get_projectile_right_boundary() if direction > 0 else -1.0
	var distance := minf(query_box.bounds.size.x, (boundary - start.x) * direction)
	if distance <= 0:
		return targets
	(query_shape as BoxShape3D).size = Vector3(distance, query_box.bounds.size.y, query_box.bounds.size.z)
	var origin := start + Vector3(direction * distance * 0.5, 0, 0)
	for geometry_comp in board.intersect(query_shape, origin):
		var target := geometry_comp.get_parent() as Character
		# 高位允许命中空中单位，但不限定目标必须在空中；屋顶坡面也会抬高普通目标。
		var allow_airborne := query_shape == _high_query_shape
		if target != null and _is_attackable_target(target, allow_airborne):
			var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
			# 检测盒有厚度；目标与盒体相交时，实际水平弹道仍可能已经进入坡面。
			# 只查询场地表面，不让攻击组件识别具体屋顶类型。
			var shot_at_target := Vector3(target_position_comp.position_3d.x, start.y, start.z)
			if board.is_under_ground(shot_at_target):
				continue
			if target_position_comp.position_3d.x < board.get_projectile_right_boundary():
				targets.append(target)
	return targets

func request_immediate_attack() -> void:
	if enabled and _attack_started:
		attack_cd_timer.start(0.01)
