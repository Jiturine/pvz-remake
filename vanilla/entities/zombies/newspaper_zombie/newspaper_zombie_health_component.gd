class_name NewspaperZombieHealthComponent extends HealthComponent
## 读报僵尸的生命组件

## 死亡动画结束后，尸体保留的时间（秒）。
var corpse_hold_time := 0.9

## 尸体淡出直至移除的时间（秒）。
var corpse_fade_time := 0.1

## 负数表示死亡动画尚未结束；结束后依次等待和淡出。
var corpse_time_left := -1.0

## 尚未扣除的流血伤害，随存档保存。
var _dying_damage_progress := 0.0

func _process(delta: float) -> void:
	super._process(delta)
	corpse_time_left = ZombieDeathEffects.update_corpse(
		get_parent() as Zombie, corpse_time_left, delta, corpse_fade_time,
	)
	if is_dying():
		_update_dying(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	corpse_hold_time = data.get("corpse_hold_time", corpse_hold_time)
	corpse_fade_time = data.get("corpse_fade_time", corpse_fade_time)

func save() -> Dictionary:
	var data := super.save()
	data["corpse_hold_time"] = corpse_hold_time
	data["corpse_fade_time"] = corpse_fade_time
	data["_dying_damage_progress"] = _dying_damage_progress
	data["corpse_time_left"] = corpse_time_left
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	corpse_hold_time = data["corpse_hold_time"]
	corpse_fade_time = data["corpse_fade_time"]
	_dying_damage_progress = data.get("_dying_damage_progress", 0.0)
	corpse_time_left = data.get("corpse_time_left", -1.0)
	
	add_post_restore(func(_context: RestoreContext) -> void:
		var zombie := get_parent() as NewspaperZombie
		if current_health == 0 and corpse_time_left < 0.0:
			_connect_death_animation_signal(zombie)
		if zombie.is_mowed \
				and not zombie.mowed_animation_end.is_connected(_on_mowed_animation_end):
			zombie.mowed_animation_end.connect(_on_mowed_animation_end, CONNECT_ONE_SHOT)
	)

func is_dying() -> bool:
	return current_health > 0 and _drop_component().has_dropped_head

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if current_health <= 0:
		return {}
	if info.get("damage_type", &"normal") == &"ash":
		return _apply_ash(damage, info)
	var result := ZombieDamage.resolve_armor(damage, info, ZombieDamage.get_armor_layers(get_parent()))
	var body_damage: int = result["body_damage"]
	result.erase("body_damage")
	if body_damage <= 0:
		return result
	var body_result := super.take_damage(body_damage, info)
	if result.has("damaged_armor"):
		body_result["damaged_armor"] = result["damaged_armor"]
	return body_result

func get_current_total_health() -> int:
	return current_health + ZombieDamage.get_total_armor_health(ZombieDamage.get_armor_layers(get_parent()))

func die(with_animation: bool = true) -> void:
	current_health = 0
	var zombie := get_parent() as NewspaperZombie
	if not with_animation:
		zombie.queue_free()
		return
	if zombie.shadow:
		zombie.shadow.hide()
	zombie.start_die()
	_connect_death_animation_signal(zombie)

func be_mowed() -> void:
	var zombie := get_parent() as NewspaperZombie
	if current_health <= 0:
		return
	current_health = 0
	if zombie.shadow:
		zombie.shadow.hide()
	zombie.start_mowed()
	zombie.mowed_animation_end.connect(_on_mowed_animation_end, CONNECT_ONE_SHOT)

func _update_dying(delta: float) -> void:
	var damage_per_second := 60.0 if max_health >= 500 else 20.0
	_dying_damage_progress += delta * damage_per_second
	var damage := int(_dying_damage_progress + 1e-9)
	if damage <= 0:
		return
	_dying_damage_progress = maxf(_dying_damage_progress - damage, 0.0)
	current_health = maxi(current_health - damage, 0)
	health_changed.emit()
	if current_health == 0:
		die()

func _on_health_changed(info: Dictionary = {}) -> void:
	if current_health == 0 and info.get("corpse_mode", &"normal") == &"remove":
		die(false)
		return
	var shield_comp := Component.require_comp(get_parent(), NewspaperShieldComponent) as NewspaperShieldComponent
	if shield_comp.current_armor_health <= 0 and not _drop_component().has_dropped_arm \
			and current_health < int(max_health * 2.0 / 3.0):
		_drop_component().drop_arm()
	if not _drop_component().has_dropped_head and current_health < int(max_health / 3.0):
		_drop_component().drop_head()

	if current_health == 0:
		die()

func _apply_ash(damage: int, info: Dictionary) -> Dictionary:
	var zombie := get_parent() as NewspaperZombie
	if current_health > damage:
		var damage_info := info.duplicate()
		damage_info["damage_type"] = &"normal"
		return take_damage(damage, damage_info)
	if not _drop_component().has_dropped_head and not zombie.has_tag(&"off_ground"):
		_spawn_charred(zombie)
	current_health = 0
	health_changed.emit()
	zombie.queue_free()
	return {"hit_layer": &"body"}

func _spawn_charred(zombie: Variant) -> void:
	ZombieDeathEffects.spawn_charred(zombie, &"zombie_charred")

func _connect_death_animation_signal(zombie: NewspaperZombie) -> void:
	if not zombie.death_animation_end.is_connected(_on_death_animation_end):
		zombie.death_animation_end.connect(_on_death_animation_end, CONNECT_ONE_SHOT)

func _on_death_animation_end() -> void:
	corpse_time_left = corpse_hold_time + corpse_fade_time

func _on_mowed_animation_end() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as NewspaperZombie
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var point := position_comp.position_3d
	point.z = board.get_ground_z(point)
	if not _drop_component().has_dropped_arm:
		_drop_component().drop_arm({
			"position_3d": point + Vector3(30.0 / 80.0 * zombie.visual_scale, 0.0, 0.0),
			"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(190.0, 220.0))) * 4.25,
			"rotation_speed": -randf_range(180.0, 360.0),
			"collision_spin": 15.0,
			"rotation": -PI / 2.0,
		})
	if not _drop_component().has_dropped_head:
		_drop_component().drop_head({
			"position_3d": point,
			"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(190.0, 220.0))) * 4.125,
			"spin_end_ratio": 0.3,
		}, {
			"position_3d": point,
			"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(190.0, 220.0))) * 6.25,
		})

	zombie.queue_free()

func _drop_component() -> NewspaperZombieDropComponent:
	return Component.require_comp(get_parent(), NewspaperZombieDropComponent) as NewspaperZombieDropComponent
