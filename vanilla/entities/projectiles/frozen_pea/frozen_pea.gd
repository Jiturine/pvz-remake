class_name FrozenPea extends Pea
## 寒冰豌豆子弹

@export var trail: FrozenPeaTrail

func save() -> Dictionary:
	var data := super.save()
	if trail:
		data["trail"] = trail.save()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if trail and data.has("trail"):
		trail.restore(data["trail"])

func hit_entity(entity: Entity) -> void:
	var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
	var result := health_comp.take_damage(damage, _get_damage_info())

	var status_comp := Component.get_comp(entity, StatusComponent) as StatusComponent
	if status_comp and result.get("hit_layer", &"none") != &"front_shield":
		var was_chilled := status_comp.has_status(&"vanilla:chilled")
		var application := {"source": self}
		status_comp.apply_status(&"vanilla:chilled", application)
		# 寒冷状态首次生效时播放，续时不会重复触发声音。
		if not was_chilled:
			Global.audio_manager.play_sfx(&"frozen")

	_play_default_splat_sound_next = _play_armor_impact(result)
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
	var splat := Global.entity_registry.create("frozen_pea_splat") as FrozenPeaSplat
	splat.global_position = global_position
	board.effects_node.add_child(splat)
