class_name CattailHomingMovementComponent extends MovementComponent
## 香蒲尖刺在三维场地中追踪目标的功能组件

const SPEED := 2.0 * 100.0 / 80.0
const TURN_ACCELERATION := 5.0
const RETARGET_INTERVAL := Vector2(0.15, 0.35)

var target: Character
var target_persistent_id := 0
var direction := Vector3.RIGHT
var age := 0.0
var _retarget_timer := 0.0

func _init() -> void:
	process_physics_priority = -100

func launch(new_target: Character) -> void:
	target = new_target
	target_persistent_id = new_target.ensure_persistent_id()
	direction = Vector3.RIGHT
	age = 0.0
	_retarget_timer = 0.0

func _physics_process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not enabled:
		return
	var projectile := get_parent() as CattailSpike
	var position_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent
	age += delta

	if _is_target_valid(projectile):
		_track_target(position_comp, delta)
	else:
		_update_retarget(delta, projectile, position_comp)

	position_comp.position_3d += direction * SPEED * delta
	_update_visual_rotation(projectile, position_comp)
	var ground_z := board.get_ground_z(position_comp.position_3d)
	position_comp.shadow_surface_z = ground_z
	if direction.z < 0.0 and position_comp.position_3d.z <= ground_z:
		projectile.hit_ground()
	elif position_comp.is_out_of_field():
		projectile.queue_free()

func _is_target_valid(projectile: Projectile) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == projectile.faction:
		return false
	if target.has_tag(&"untargetable"):
		return false
	if target.has_tag(&"airborne"):
		return false
	if target.has_tag(&"off_ground"):
		return false
	var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
	var candidate_board := target.context as Board
	if candidate_position_comp != null and candidate_board != null \
			and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
		return false
	return Component.get_comp(target, GeometryComponent) != null

func _track_target(position_comp: Position3DComponent, delta: float) -> void:
	var geometry_comp := Component.require_comp(target, GeometryComponent) as GeometryComponent
	var desired := geometry_comp.get_center_3d() - position_comp.position_3d
	if not desired.is_zero_approx():
		# 不直接朝向目标，而是逐帧给当前速度方向叠加一个渐强偏移。
		direction = (direction + desired.normalized() * TURN_ACCELERATION * age * delta).normalized()

func _update_retarget(delta: float, projectile: Projectile,
		position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	target = null
	target_persistent_id = 0
	_retarget_timer -= delta
	if _retarget_timer > 0.0:
		return
	var new_target := _find_target(board, projectile, position_comp.position_3d)
	if new_target:
		target = new_target
		target_persistent_id = new_target.ensure_persistent_id()
		_retarget_timer = 0.0
	else:
		_retarget_timer = randf_range(RETARGET_INTERVAL.x, RETARGET_INTERVAL.y)

func _find_target(board: Board, projectile: Projectile, origin: Vector3) -> Character:
	var best: Character
	var best_score := -INF
	var origin_2d := board.coord_3d_to_2d(origin)
	for entity in board.get_entities(&"zombie"):
		var candidate := entity as Character
		if not is_instance_valid(candidate) or candidate.is_queued_for_deletion():
			continue
		var candidate_health_comp := Component.get_comp(candidate, HealthComponent) as HealthComponent
		if candidate_health_comp == null or not candidate_health_comp.is_alive() or candidate.faction == projectile.faction:
			continue
		if candidate.has_tag(&"untargetable"):
			continue
		var candidate_position_comp := Component.get_comp(candidate, Position3DComponent) as Position3DComponent
		var candidate_board := candidate.context as Board
		if candidate_position_comp != null and candidate_board != null \
				and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
			continue
		var geometry_comp := Component.get_comp(candidate, GeometryComponent) as GeometryComponent
		if geometry_comp == null:
			continue
		var score := -origin_2d.distance_to(board.coord_3d_to_2d(geometry_comp.get_center_3d()))
		if candidate.has_tag(&"flying"):
			score += 10000.0
		if best == null or score > best_score:
			best = candidate
			best_score = score
	return best

func _update_visual_rotation(projectile: CattailSpike,
		position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	# 三维方向不能直接作为 Sprite2D 角度；先用当前场地规则投影两个相邻点。
	var screen_origin := board.coord_3d_to_2d(position_comp.position_3d)
	var screen_next := board.coord_3d_to_2d(position_comp.position_3d + direction)
	var screen_direction := screen_next - screen_origin
	if not screen_direction.is_zero_approx():
		projectile.body.rotation = screen_direction.angle()

func save() -> Dictionary:
	return {
		"target_id": target.ensure_persistent_id() if is_instance_valid(target) else target_persistent_id,
		"direction": direction,
		"age": age,
		"retarget_timer": _retarget_timer,
	}

func restore(data: Dictionary) -> void:
	target_persistent_id = data.get("target_id", 0)
	direction = data.get("direction", Vector3.RIGHT)
	age = data.get("age", 0.0)
	_retarget_timer = data.get("retarget_timer", 0.0)
	add_post_restore(func(context: RestoreContext) -> void:
		target = context.find_entity(target_persistent_id) as Character
		if not is_instance_valid(target):
			_retarget_timer = 0.0
	)
