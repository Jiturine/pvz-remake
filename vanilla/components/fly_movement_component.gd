class_name FlyMovementComponent extends MovementComponent

var direction: Vector3 = Vector3.ZERO

var speed: float = 0.0

func _physics_process(delta: float):
	var board := (get_parent() as Entity).context as Board
	if enabled:
		var position3d_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
		position3d_comp.position_3d += direction * speed * delta
		var new_ground_z := board.get_ground_z(position3d_comp.position_3d)
		position3d_comp.shadow_surface_z = new_ground_z
		var projectile := get_parent() as Projectile
		if projectile and position3d_comp.position_3d.z <= new_ground_z:
			projectile.hit_ground()
			return
		if position3d_comp.is_out_of_field():
			get_parent().queue_free()

func initialize(data: Dictionary) -> void:
	direction = data.get("direction", direction)
	speed = data.get("speed", speed)

func save() -> Dictionary:
	return {
		"direction": direction,
		"speed": speed,
	}

func restore(data: Dictionary):
	direction = data["direction"]
	speed = data["speed"]
