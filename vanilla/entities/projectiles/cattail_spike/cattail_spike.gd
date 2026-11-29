class_name CattailSpike extends Projectile
## 香蒲尖刺

## 随飞行方向旋转的弹体根节点。
@export var body: Node2D

func _physics_process(_delta: float) -> void:
	var board := self.context as Board
	var movement_comp := Component.require_comp(self, CattailHomingMovementComponent) as CattailHomingMovementComponent
	if not is_instance_valid(movement_comp.target):
		return
	var geometry_comp := Component.require_comp(self, SphereGeometryComponent) as SphereGeometryComponent
	for hit_geometry_comp in board.intersect(geometry_comp.shape, geometry_comp.get_center_3d()):
		if hit_geometry_comp.get_parent() == movement_comp.target:
			hit_entity(movement_comp.target)
			return

func hit_entity(entity: Entity) -> void:
	var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	var movement_comp := Component.require_comp(self, CattailHomingMovementComponent) as CattailHomingMovementComponent
	LawnAudio.projectile_impact(entity as Character)
	health_comp.take_damage(damage, {
		"source": self,
		"origin": position_comp.position_3d,
		"direction": movement_comp.direction,
	})
	queue_free()

func hit_ground() -> void:
	LawnAudio.projectile_impact(null)
	queue_free()
