class_name Melon extends LobbedProjectile
## 西瓜投射物

var splash_box := BoxRange3D.from_axis_ranges(
	20.0 / 80.0, 20.0 / 80.0 + 60.0 / 80.0,
	-1.0, 1.0,
	-60.0 / 80.0, 60.0 / 80.0,
)
var _splash_gizmo_id := -1

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	super.enter_context(board)
	if _splash_gizmo_id == -1:
		_splash_gizmo_id = Global.gizmo_manager.add_box(self,
			func() -> Vector3:
				return splash_box.to_world((Component.require_comp(self, Position3DComponent) as Position3DComponent).position_3d).get_center(),
			func() -> Vector3: return splash_box.get_half_extents(),
			Color(0.3, 0.9, 0.5), &"attack")

func exit_context() -> void:
	if _splash_gizmo_id != -1:
		Global.gizmo_manager.remove(_splash_gizmo_id)
		_splash_gizmo_id = -1
	super.exit_context()

func _hit_target(
	direct_target: Character,
	_health_comp: HealthComponent,
	origin: Vector3,
	direction: Vector3,
) -> void:
	var targets := _find_splash_targets(origin)
	var secondary_count := targets.size() - (1 if targets.has(direct_target) else 0)
	var splash_damage := int(damage / 3)
	var total_splash_damage := splash_damage * secondary_count
	var max_splash_damage := damage * 7
	if total_splash_damage > max_splash_damage:
		splash_damage = maxi(int(damage * max_splash_damage / (total_splash_damage * 3)), 1)

	# 物理碰撞确定的直击目标始终命中；原版溅射 trait 会同时伤害盾牌与本体。
	if not targets.has(direct_target):
		targets.append(direct_target)
	for target in targets:
		var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
		health_comp.take_damage(damage if target == direct_target else splash_damage, {
			"source": self,
			"origin": origin,
			"direction": direction,
			"armor_mode": &"hit_front_shield_and_body",
		})

func _find_splash_targets(origin: Vector3) -> Array[Character]:
	var board := self.context as Board
	var result: Array[Character] = []
	var shape := BoxShape3D.new()
	shape.size = splash_box.bounds.size
	var center := splash_box.to_world(origin).get_center()
	for geometry_comp in board.intersect(shape, center):
		var target := geometry_comp.get_parent() as Zombie
		if target == null or result.has(target):
			continue
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			continue
		var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
		if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == faction:
			continue
		if target.has_tag(&"untargetable"):
			continue
		if target.has_tag(&"airborne"):
			continue
		if target.has_tag(&"off_ground"):
			continue
		var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
		var candidate_board := target.context as Board
		if candidate_position_comp != null and candidate_board != null \
				and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
			continue
		# 地下钻行仍是明确的不可溅射状态，不因爆点恰好接近地面而命中。
		if target.has_tag(&"underground"):
			continue
		var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
		if absf(target_position_comp.position_3d.y - origin.y) > 1.0:
			continue
		result.append(target)
	return result

func _initial_rotation() -> float:
	return -2.0 * PI / 5.0 # -72°

func _splat_entity_id() -> StringName:
	return &"melon_impact"

func _play_impact_sound(target: Character) -> void:
	LawnAudio.projectile_impact(target, &"melon_impact", true)
