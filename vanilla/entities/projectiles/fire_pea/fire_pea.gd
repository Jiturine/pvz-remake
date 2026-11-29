class_name FirePea extends Pea
## 火焰豌豆子弹

## 溅射范围
var splash_box := BoxRange3D.from_axis_ranges(
	0.0, 100.0 / 80.0, 
	-0.4, 0.4, 
	-0.5, 0.5
)

## 未削减的溅射伤害
var splash_damage := 13

var animation_time_scale := 0.0

var restored_animation_position := 0.0

func _ready() -> void:
	if animation_time_scale <= 0.0:
		animation_time_scale = randf_range(50.0 / 12.0, 80.0 / 12.0)
	var player := get_node("AnimationPlayer") as AnimationPlayer
	player.play(&"Rolling", -1.0, animation_time_scale)
	if restored_animation_position > 0.0:
		player.seek(restored_animation_position, true)

func save() -> Dictionary:
	var data := super.save()
	data["splash_damage"] = splash_damage
	data["animation_time_scale"] = animation_time_scale
	var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	data["animation_position"] = player.current_animation_position if player else 0.0
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	splash_damage = data.get("splash_damage", splash_damage)
	animation_time_scale = data.get("animation_time_scale", animation_time_scale)
	restored_animation_position = data.get("animation_position", 0.0)

func hit_entity(entity: Entity) -> void:
	var primary := entity as Character
	var health_comp := Component.require_comp(primary, HealthComponent) as HealthComponent
	var direct_info := _get_damage_info()
	var armor_comp := Component.get_comp(primary, ZombieArmorComponent) as ZombieArmorComponent
	if primary.has_tag(&"fire_resistant") \
		or (armor_comp is FrontShieldArmorComponent and armor_comp.can_absorb_damage(direct_info)):
		LawnAudio.projectile_impact(primary)
		health_comp.take_damage(damage, direct_info)
		queue_free()
		return
	LawnAudio.projectile_impact(primary, &"ignite", false)
	# 同时移除寒冷和冰冻，仅作用于火豆的直击主目标
	var status_comp := Component.get_comp(primary, StatusComponent) as StatusComponent
	if status_comp:
		status_comp.remove_status(&"vanilla:chilled")
		status_comp.remove_status(&"vanilla:frozen")
	direct_info["armor_mode"] = &"hit_front_shield_and_body"
	health_comp.take_damage(damage, direct_info)
	_apply_splash_damage(primary)
	_spawn_fire_effect()
	queue_free()

## 撞地仍结算周围目标的溅射伤害，并生成火焰动画
func hit_ground() -> void:
	LawnAudio.projectile_impact(null, &"ignite", false)
	_apply_splash_damage(null)
	_spawn_fire_effect()
	queue_free()

func _apply_splash_damage(primary: Character) -> void:
	var targets := _find_splash_targets(primary)
	var other_count := targets.size()
	var actual_splash_damage := splash_damage
	if actual_splash_damage * other_count > damage:
		actual_splash_damage = maxi(int(float(damage * damage) / float(actual_splash_damage * other_count * 3)), 1)
	for target in targets:
		(Component.require_comp(target, HealthComponent) as HealthComponent).take_damage(actual_splash_damage, {
			"source": self,
			"origin": (Component.require_comp(self, Position3DComponent) as Position3DComponent).position_3d,
			"direction": (Component.require_comp(self, FlyMovementComponent) as FlyMovementComponent).direction,
			"armor_mode": &"hit_front_shield_and_body",
		})

func _find_splash_targets(primary: Character) -> Array[Character]:
	var board := self.context as Board
	var result: Array[Character] = []
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	var shape := BoxShape3D.new()
	shape.size = splash_box.bounds.size
	var origin := splash_box.to_world(position_comp.position_3d).get_center()
	for geometry_comp in board.intersect(shape, origin):
		var target := geometry_comp.get_parent() as Character
		if not target or target == primary or result.has(target) or target.faction == faction \
			or target.has_tag(&"fire_resistant"):
			continue
		# 二类防具对火球溅射完全隔离；它既不受溅射，盾后的身体也不受伤。
		var shield_comp := Component.get_comp(target, FrontShieldArmorComponent) as FrontShieldArmorComponent
		if shield_comp and shield_comp.can_absorb_damage({}):
			continue
		if GameplayQuery.is_alive(target):
			result.append(target)
	return result

func _spawn_fire_effect() -> void:
	var board := self.context as Board
	var fire := Global.entity_registry.create(&"fire", &"classic") as Fire
	fire.scale = Vector2(0.7, 0.4)
	board.add_effect(fire, global_position)
