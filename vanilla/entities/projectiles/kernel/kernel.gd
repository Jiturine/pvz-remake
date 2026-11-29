class_name Kernel extends LobbedProjectile

func _spin_speed_range() -> Vector2: return Vector2(-20.0, -8.0)
func _splat_entity_id() -> StringName: return &"kernel_splat"

func _play_impact_sound(target: Character) -> void:
	LawnAudio.projectile_impact(target, &"kernel_splat", false)
