class_name LobbedMovementComponent extends MovementComponent
## 投掷类子弹的移动组件

## 三维弹道的飞行时间(秒)，投手使用同一时间预判目标位置。
const FLIGHT_TIME := 1.2

var velocity := Vector3.ZERO

## 重力
var gravity := 0.115 * 100.0 * 100.0 / 80.0 # 0.115 px/tick² 的

var age := 0.0

func _physics_process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not enabled:
		return
	var projectile := get_parent() as Projectile
	var position_comp := Component.require_comp(projectile, Position3DComponent) as Position3DComponent
	velocity.z -= gravity * delta
	position_comp.position_3d += velocity * delta
	age += delta

	var ground_z := board.get_ground_z(position_comp.position_3d)
	position_comp.shadow_surface_z = ground_z
	# 上升阶段不会攻击；下降阶段则在每次移动后立刻查询完整的 3D Geometry。
	# 命中优先于落地，避免本帧同时进入僵尸和地面时被误判为落空。
	if is_descending() and (projectile as LobbedProjectile).try_hit_target():
		return
	if is_descending() and position_comp.position_3d.z <= ground_z:
		# 离散步进通常会越过地面；先钳回连续表面，让子弹消失点、影子和
		# 破裂效果共享同一个精确落点。
		position_comp.position_3d.z = ground_z
		position_comp.calc_position_2d()
		projectile.hit_ground()
	elif position_comp.is_out_of_field():
		projectile.queue_free()

func initialize(data: Dictionary) -> void:
	velocity = data.get("velocity", velocity)
	gravity = data.get("gravity", gravity)

## 以统一飞行时间计算弹道。目标可以在不同屋顶高度上，
## 因此竖直初速由真实的起点和落点高度求得，而不是假设地面永远为 z=0。
func launch(origin: Vector3, landing: Vector3) -> void:
	velocity.x = (landing.x - origin.x) / FLIGHT_TIME
	velocity.y = (landing.y - origin.y) / FLIGHT_TIME
	velocity.z = (landing.z - origin.z) / FLIGHT_TIME + 0.5 * gravity * FLIGHT_TIME
	age = 0.0

func is_descending() -> bool:
	return velocity.z <= 0.0

func save() -> Dictionary:
	return {
		"velocity": velocity,
		"gravity": gravity,
		"age": age,
	}

func restore(data: Dictionary) -> void:
	velocity = data["velocity"]
	gravity = data.get("gravity", gravity)
	age = data.get("age", 0.0)
