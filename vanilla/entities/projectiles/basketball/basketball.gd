class_name Basketball extends LobbedProjectile
## 投篮车发射的篮球

var target_coord := Vector2i(-1, -1)

func save() -> Dictionary:
	var data := super.save()
	data["target_coord"] = target_coord
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	target_coord = data.get("target_coord", Vector2i(-1, -1))

## 配置起点、落点和目标格，并启动固定 1.2 秒的原版弹道。
func launch(origin: Vector3, landing: Vector3, coord: Vector2i) -> void:
	target_coord = coord
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	position_comp.position_3d = origin
	(Component.require_comp(self, LobbedMovementComponent) as LobbedMovementComponent).launch(
		origin, landing)

func try_hit_target() -> bool:
	var movement_comp := Component.require_comp(self, LobbedMovementComponent) as LobbedMovementComponent
	# 到达预定落点前不结算途中植物，避免下降时提前撞上前一列。
	if movement_comp.age < LobbedMovementComponent.FLIGHT_TIME:
		return false
	return super.try_hit_target()

func _hit_target(target: Character, health_comp: HealthComponent,
	origin: Vector3, direction: Vector3,
) -> void:
	var board := self.context as Board
	var target_plant := target as Plant
	if target_plant == null:
		return
	var coord: Variant = board.find_plant_grid_coord(target_plant)
	if coord != null:
		# 同格植物按层选择受击者，不由碰撞体的遍历顺序决定。
		for slot in [&"main", &"shell", &"bottom"]:
			var plant := board.get_plant(coord, slot)
			if plant and _is_valid_attack_candidate(plant, faction):
				target_plant = plant
				break
		health_comp = Component.require_comp(target_plant, HealthComponent) as HealthComponent
	var umbrella_comp := _find_protecting_umbrella(target_coord if coord == null else coord)
	if umbrella_comp:
		Global.audio_manager.play_sfx(&"umbrella")
		umbrella_comp.reflect_airborne_threat()
		# 拦截后由无碰撞的视觉粒子接替篮球，原弹射物仍按命中流程销毁。
		var reflection := Global.entity_registry.create(&"umbrella_reflect", &"classic")
		board.add_effect(reflection, board.coord_3d_to_2d(origin))
		return
	health_comp.take_damage(damage, {
		"source": self,
		"origin": origin,
		"direction": direction,
		"damage_type": &"projectile",
	})

func _find_protecting_umbrella(coord: Vector2i) -> UmbrellaLeafComponent:
	var board := self.context as Board
	for entity in board.get_entities(&"plant"):
		var umbrella_comp := Component.get_comp(entity, UmbrellaLeafComponent) as UmbrellaLeafComponent
		if umbrella_comp and umbrella_comp.protects_grid(coord):
			return umbrella_comp
	return null

func _spawn_splat() -> void:
	Global.audio_manager.play_sfx(&"splat")

func _initial_rotation() -> float:
	return randf_range(0.0, TAU)

func _spin_speed_range() -> Vector2:
	return Vector2(5.0, 10.0)

func _shadow_base_scale() -> float:
	return 1.1
