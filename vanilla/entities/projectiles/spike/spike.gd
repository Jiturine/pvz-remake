class_name Spike extends DirectHitProjectile
## 仙人掌尖刺

# 尖刺能命中空中目标
func _can_hit_target(target: Character) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == faction:
		return false
	if target.has_tag(&"untargetable"):
		return false
	if target.has_tag(&"off_ground"):
		return false
	var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
	var candidate_board := target.context as Board
	if candidate_position_comp != null and candidate_board != null \
			and candidate_position_comp.position_3d.x > candidate_board.get_projectile_right_boundary():
		return false
	return true

func hit_entity(entity: Entity) -> void:
	var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
	LawnAudio.projectile_impact(entity as Character)
	health_comp.take_damage(damage, _get_damage_info())
	queue_free()

func hit_ground() -> void:
	LawnAudio.projectile_impact(null)
	queue_free()

func _get_damage_info() -> Dictionary:
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	var movement_comp := Component.get_comp(self, FlyMovementComponent) as FlyMovementComponent
	return {
		"source": self,
		"origin": position_comp.position_3d,
		"direction": movement_comp.direction if movement_comp else Vector3.ZERO,
	}
