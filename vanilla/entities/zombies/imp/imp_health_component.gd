class_name ImpHealthComponent extends HealthComponent
## 小鬼僵尸的生命组件

## 死亡动画结束后，尸体保留的时间（秒）
var corpse_hold_time := 0.9

## 尸体淡出直至移除的时间（秒）
var corpse_fade_time := 0.1

## 负数表示死亡动画尚未结束；结束后依次等待和淡出。
var corpse_time_left := -1.0

func _process(delta: float) -> void:
	super._process(delta)
	corpse_time_left = ZombieDeathEffects.update_corpse(
		get_parent() as Zombie, corpse_time_left, delta, corpse_fade_time,
	)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	corpse_hold_time = data.get("corpse_hold_time", corpse_hold_time)
	corpse_fade_time = data.get("corpse_fade_time", corpse_fade_time)

func save() -> Dictionary:
	var data := super.save()
	data["corpse_hold_time"] = corpse_hold_time
	data["corpse_fade_time"] = corpse_fade_time
	data["corpse_time_left"] = corpse_time_left
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	corpse_hold_time = data["corpse_hold_time"]
	corpse_fade_time = data["corpse_fade_time"]
	corpse_time_left = data.get("corpse_time_left", -1.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		var zombie := get_parent() as Imp
		if current_health == 0 and corpse_time_left < 0.0:
			_connect_death_animation_signal(zombie)
	)

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if current_health <= 0:
		return {}
	if info.get("damage_type", &"normal") == &"ash":
		return _apply_ash(damage, info)
	if damage <= 0:
		return {}
	return super.take_damage(damage, info)

## 小鬼没有临死流血阶段；死亡动作隐藏断肢，这里只生成对应碎片

func die(with_animation: bool = true) -> void:
	current_health = 0
	var zombie := get_parent() as Imp
	if not with_animation:
		zombie.queue_free()
		return
	if zombie.shadow:
		zombie.shadow.hide()
	_drop_component().drop_arm()
	_drop_component().drop_head()
	zombie.start_die()
	_connect_death_animation_signal(zombie)

func be_mowed() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as Imp
	if current_health <= 0:
		return
	current_health = 0
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var point := position_comp.position_3d
	point.z = board.get_ground_z(point)
	_drop_component().drop_arm({"position_3d": point, "velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(190.0, 220.0))) * 4.25})
	_drop_component().drop_head({"position_3d": point, "velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(190.0, 220.0))) * 4.125})
	zombie.exit_context()
	zombie.queue_free()

func _on_health_changed(info: Dictionary = {}) -> void:
	if current_health == 0:
		die(info.get("corpse_mode", &"normal") != &"remove")

func _apply_ash(damage: int, info: Dictionary) -> Dictionary:
	var zombie := get_parent() as Imp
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

func _spawn_charred(zombie: Imp) -> void:
	ZombieDeathEffects.spawn_charred(zombie, &"imp_charred")

func _connect_death_animation_signal(zombie: Imp) -> void:
	if not zombie.death_animation_end.is_connected(_on_death_animation_end):
		zombie.death_animation_end.connect(_on_death_animation_end, CONNECT_ONE_SHOT)

func _on_death_animation_end() -> void:
	corpse_time_left = corpse_hold_time + corpse_fade_time

func _drop_component() -> ImpDropComponent:
	return Component.require_comp(get_parent(), ImpDropComponent) as ImpDropComponent
