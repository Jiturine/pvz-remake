class_name Pea extends DirectHitProjectile
## 豌豆子弹

var _play_default_splat_sound_next := true

func hit_entity(entity: Entity) -> void:
	var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
	LawnAudio.projectile_impact(entity as Character)
	health_comp.take_damage(damage, _get_damage_info())
	_play_default_splat_sound_next = false
	_spawn_splat()
	queue_free()

func hit_ground() -> void:
	_spawn_splat()
	queue_free()

func _spawn_splat() -> void:
	var board := self.context as Board
	if _play_default_splat_sound_next:
		Global.audio_manager.play_sfx(&"splat")
	_play_default_splat_sound_next = true
	var pea_splat := Global.entity_registry.create("pea_splat", "classic") as PeaSplat
	pea_splat.global_position = self.global_position
	board.effects_node.add_child(pea_splat)

# 根据实际受伤的防具选择音效
func _play_armor_impact(damage_result: Dictionary) -> bool:
	var armor_comp := damage_result.get("damaged_armor") as ZombieArmorComponent
	if armor_comp is ConeArmorComponent or armor_comp is FootballHelmetArmorComponent or armor_comp is DiggerHelmetArmorComponent:
		Global.audio_manager.play_sfx(&"plastic_hit")
	elif armor_comp is BucketArmorComponent:
		Global.audio_manager.play_sfx(&"shield_hit")
		return false
	return true

func _get_damage_info() -> Dictionary:
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	var movement_comp := Component.get_comp(self, FlyMovementComponent) as FlyMovementComponent
	return {
		"source": self,
		"origin": position_comp.position_3d,
		"direction": movement_comp.direction if movement_comp else Vector3.ZERO,
	}
