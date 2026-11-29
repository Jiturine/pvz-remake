class_name Butter extends LobbedProjectile

func _initial_rotation() -> float: return deg_to_rad(-50.4)

func _splat_entity_id() -> StringName: return &"butter_splat"

func _after_hit(target: Character) -> void:
	var statuses_comp := Component.get_comp(target, StatusComponent) as StatusComponent
	if statuses_comp:
		var application := {"source": self}
		statuses_comp.apply_status(&"vanilla:buttered", application)

func _play_impact_sound(target: Character) -> void:
	LawnAudio.projectile_impact(target, &"butter", true)
