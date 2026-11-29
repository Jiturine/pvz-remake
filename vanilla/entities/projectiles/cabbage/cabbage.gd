class_name Cabbage extends LobbedProjectile

func _initial_rotation() -> float: return deg_to_rad(-50.4)

func _splat_entity_id() -> StringName: return &"cabbage_splat"
