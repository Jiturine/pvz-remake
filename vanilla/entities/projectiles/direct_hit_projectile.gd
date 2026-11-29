@abstract class_name DirectHitProjectile extends Projectile
## 使用自身 Geometry 检测并命中首个敌对角色的直线型子弹基类

func _physics_process(_delta: float) -> void:
	var board := self.context as Board
	if is_queued_for_deletion():
		return
	var projectile_geometry_comp := Component.require_comp(self, SphereGeometryComponent) as SphereGeometryComponent
	for geometry_comp in board.intersect(
		projectile_geometry_comp.shape,
		projectile_geometry_comp.get_center_3d(),
	):
		var target := geometry_comp.get_parent() as Character
		if not _can_hit_target(target):
			continue
		hit_entity(target)
		return

@abstract func hit_entity(entity: Entity)

func _can_hit_target(target: Character) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == faction:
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
	return true
