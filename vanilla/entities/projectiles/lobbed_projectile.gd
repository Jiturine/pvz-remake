class_name LobbedProjectile extends Projectile
## 投掷类子弹

## 原大小的影子对应的高度
const SHADOW_HEIGHT_REFERENCE := 200.0 / 80.0

@export var body: Node2D

@export var shadow: Sprite2D

## 子弹旋转速度
var spin_speed := 0.0

func _ready() -> void:
	if spin_speed == 0.0:
		# 配置沿用原版角度；原版绘制矩阵与 Godot 的旋转正方向相反。
		body.rotation = -_initial_rotation()
		var speed_range := _spin_speed_range()
		spin_speed = -randf_range(speed_range.x, speed_range.y)

func _process(delta: float) -> void:
	var board := self.context as Board
	body.rotation += spin_speed * delta
	var position_comp := Component.get_comp(self, Position3DComponent) as Position3DComponent
	if position_comp and board:
		var height := maxf(position_comp.position_3d.z - position_comp.shadow_surface_z, 0.0)
		var factor := _shadow_base_scale() * SHADOW_HEIGHT_REFERENCE / (height + SHADOW_HEIGHT_REFERENCE)
		shadow.scale = Vector2.ONE * factor

func save() -> Dictionary:
	var data := super.save()
	data["spin_speed"] = spin_speed
	data["body_rotation"] = body.rotation
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	spin_speed = data.get("spin_speed", spin_speed)
	body.rotation = data.get("body_rotation", body.rotation)

## 由移动组件在更新本帧 3D 坐标后调用，避免节点处理顺序令碰撞查询落后一帧。
func try_hit_target() -> bool:
	var board := self.context as Board
	if is_queued_for_deletion():
		return false
	var movement_comp := Component.require_comp(self, LobbedMovementComponent) as LobbedMovementComponent
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	var geometry_comp := Component.require_comp(self, SphereGeometryComponent) as SphereGeometryComponent
	for geo_comp in board.intersect(geometry_comp.shape, geometry_comp.get_center_3d()):
		var target := geo_comp.get_parent() as Character
		if not _is_valid_attack_candidate(target, faction): continue
		var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
		_play_impact_sound(target)
		_hit_target(target, health_comp, position_comp.position_3d, movement_comp.velocity)
		_spawn_splat()
		queue_free()
		return true
	return false

func hit_ground() -> void:
	_play_impact_sound(null)
	_spawn_splat()
	queue_free()

func _spawn_splat() -> void:
	var board := self.context as Board
	var splat := Global.entity_registry.create(_splat_entity_id(), &"classic") as Node2D
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	board.add_effect(
		splat,
		board.coord_3d_to_2d(position_comp.position_3d),
	)

func _hit_target(target: Character, health_comp: HealthComponent, origin: Vector3, direction: Vector3) -> void:
	health_comp.take_damage(damage, {
		"source": self, 
		"origin": origin,
		"direction": direction, 
		"armor_mode": &"bypass_front_shield"
	})
	_after_hit(target)

func _after_hit(_target: Character) -> void: pass

func _initial_rotation() -> float: 
	return 0.0

func _spin_speed_range() -> Vector2: 
	return Vector2(-8.0, -2.0)

func _shadow_base_scale() -> float: 
	return 1.6

func _splat_entity_id() -> StringName: 
	return &""

func _is_valid_attack_candidate(target: Character, faction: Character.Faction) -> bool:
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

func _play_impact_sound(target: Character) -> void:
	LawnAudio.projectile_impact(target)
