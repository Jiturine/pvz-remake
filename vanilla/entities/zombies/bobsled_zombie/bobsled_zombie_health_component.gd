class_name BobsledZombieHealthComponent extends HealthComponent
## 管理单个雪橇队员的断肢、临死流血、灰烬和死亡，并在死亡时释放座位。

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
		var zombie := get_parent() as BobsledZombie
		if current_health == 0 and corpse_time_left < 0.0:
			_connect_death_animation_signal(zombie)
	)

func is_dying() -> bool:
	return current_health > 0 and _drop_component().has_dropped_head

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if current_health <= 0 or damage <= 0:
		return {}
	var movement_comp := Component.require_comp(get_parent(), BobsledZombieMovementComponent) as BobsledZombieMovementComponent
	if movement_comp.riding:
		var team_comp := Component.require_comp(movement_comp.sled, BobsledTeamComponent) as BobsledTeamComponent
		if team_comp.phase != BobsledTeamComponent.Phase.Crashing or team_comp.members[0] != get_parent():
			return {}
	if info.get("damage_type", &"normal") == &"ash":
		return _apply_ash(damage, info)
	return super.take_damage(damage, info)

func die(with_animation: bool = true) -> void:
	var movement_comp := Component.require_comp(get_parent(), BobsledZombieMovementComponent) as BobsledZombieMovementComponent
	if movement_comp.riding:
		(Component.require_comp(movement_comp.sled, BobsledTeamComponent) as BobsledTeamComponent).destroy_team()
		return
	current_health = 0
	var zombie := get_parent() as BobsledZombie
	(Component.require_comp(zombie, BobsledZombieMovementComponent) as BobsledZombieMovementComponent).leave_sled()
	if not with_animation:
		zombie.queue_free()
		return
	zombie.start_die()
	_connect_death_animation_signal(zombie)

func be_mowed() -> void:
	if current_health <= 0:
		return
	die(false)
	health_changed.emit()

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
	if not _drop_component().has_dropped_arm and current_health < int(max_health * 2.0 / 3.0):
		_drop_component().drop_arm()
	if not _drop_component().has_dropped_head and current_health < int(max_health / 3.0):
		_drop_component().drop_head()
	if current_health == 0:
		die()

func _apply_ash(damage: int, info: Dictionary) -> Dictionary:
	var zombie := get_parent() as BobsledZombie
	if current_health > damage:
		var damage_info := info.duplicate()
		damage_info["damage_type"] = &"normal"
		return take_damage(damage, damage_info)
	if not _drop_component().has_dropped_head and not zombie.has_tag(&"off_ground"):
		_spawn_charred(zombie)
	(Component.require_comp(zombie, BobsledZombieMovementComponent) as BobsledZombieMovementComponent).leave_sled()
	current_health = 0
	health_changed.emit()
	zombie.queue_free()
	return {"hit_layer": &"body"}

func _spawn_charred(zombie: BobsledZombie) -> void:
	ZombieDeathEffects.spawn_charred(zombie, &"zombie_charred")

func _connect_death_animation_signal(zombie: BobsledZombie) -> void:
	if not zombie.death_animation_end.is_connected(_on_death_animation_end):
		zombie.death_animation_end.connect(_on_death_animation_end, CONNECT_ONE_SHOT)

func _on_death_animation_end() -> void:
	corpse_time_left = corpse_hold_time + corpse_fade_time

func _drop_component() -> BobsledZombieDropComponent:
	return Component.require_comp(get_parent(), BobsledZombieDropComponent) as BobsledZombieDropComponent
