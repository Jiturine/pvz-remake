class_name Star extends DirectHitProjectile

@export var body: Node2D

var spin_speed := 0.0

func _ready() -> void:
	if spin_speed == 0.0:
		spin_speed = randf_range(5.0, 10.0) * (-1.0 if randi() % 2 == 0 else 1.0)

func _process(delta: float) -> void:
	body.rotation += spin_speed * delta

func save() -> Dictionary:
	var data := super.save()
	data["spin_speed"] = spin_speed
	data["body_rotation"] = body.rotation
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	spin_speed = data.get("spin_speed", spin_speed)
	body.rotation = data.get("body_rotation", body.rotation)

func hit_entity(entity: Entity) -> void:
	LawnAudio.projectile_impact(entity as Character)
	(Component.require_comp(entity, HealthComponent) as HealthComponent).take_damage(damage, _get_damage_info())
	_spawn_splat()
	queue_free()

func hit_ground() -> void:
	LawnAudio.projectile_impact(null)
	_spawn_splat()
	queue_free()

func _spawn_splat() -> void:
	var board := self.context as Board
	var splat := Global.entity_registry.create(&"star_splat", "classic") as SaveableParticle
	splat.global_position = global_position
	board.effects_node.add_child(splat)

func _get_damage_info() -> Dictionary:
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	var movement_comp := Component.get_comp(self, FlyMovementComponent) as FlyMovementComponent
	return {
		"source": self,
		"origin": position_comp.position_3d,
		"direction": movement_comp.direction if movement_comp else Vector3.ZERO,
	}
