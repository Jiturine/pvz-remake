class_name ZombieYetiHealthComponent extends HealthComponent
## 雪人僵尸的生命组件

## 死亡动画结束后，尸体保留的时间（秒）
var corpse_hold_time := 0.9

## 尸体淡出直至移除的时间（秒）
var corpse_fade_time := 0.1

## 负数表示死亡动画尚未结束；结束后依次等待和淡出。
var corpse_time_left := -1.0

## 手臂是否已掉落。

## 死亡时掉落的钻石数量。
var diamond_count := 4

## 死亡奖励只发放一次，随存档保存。
var has_dropped_diamonds := false

## 尚未扣除的流血伤害（不足 1 点），随存档保存。
var _dying_damage_progress: float = 0.0

func _process(delta: float) -> void:
	super._process(delta)
	corpse_time_left = ZombieDeathEffects.update_corpse(
		get_parent() as Zombie, corpse_time_left, delta, corpse_fade_time,
	)
	if is_dying():
		_update_dying(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	diamond_count = data.get("diamond_count", diamond_count)
	corpse_hold_time = data.get("corpse_hold_time", corpse_hold_time)
	corpse_fade_time = data.get("corpse_fade_time", corpse_fade_time)

func save() -> Dictionary:
	var data := super.save()
	data["corpse_hold_time"] = corpse_hold_time
	data["corpse_fade_time"] = corpse_fade_time
	data["diamond_count"] = diamond_count
	data["has_dropped_diamonds"] = has_dropped_diamonds
	data["_dying_damage_progress"] = _dying_damage_progress
	data["corpse_time_left"] = corpse_time_left
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	corpse_hold_time = data["corpse_hold_time"]
	corpse_fade_time = data["corpse_fade_time"]
	diamond_count = data["diamond_count"]
	has_dropped_diamonds = data["has_dropped_diamonds"]
	_dying_damage_progress = data.get("_dying_damage_progress", 0.0)
	corpse_time_left = data.get("corpse_time_left", -1.0)
	
	add_post_restore(func(_context: RestoreContext) -> void:
		var zombie := get_parent() as ZombieYeti
		if current_health == 0 and corpse_time_left < 0.0:
			_connect_death_animation_signal(zombie)
	)

func is_dying() -> bool:
	return current_health > 0 and _drop_component().has_dropped_head

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if current_health <= 0:
		return {}
	if info.get("damage_type", &"normal") == &"ash":
		return _apply_ash(damage, info)
	if damage <= 0:
		return {}
	return super.take_damage(damage, info)

func die(with_animation: bool = true) -> void:
	current_health = 0
	_drop_diamonds()
	var zombie := get_parent() as ZombieYeti
	if not with_animation:
		zombie.queue_free()
		return
	if zombie.shadow:
		zombie.shadow.hide()
	zombie.start_die()
	_connect_death_animation_signal(zombie)

func be_mowed() -> void:
	kill({"corpse_mode": &"remove"})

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
	if not _drop_component().has_dropped_arm \
			and current_health < int(max_health * 2.0 / 3.0):
		_drop_component().drop_arm()
	if not _drop_component().has_dropped_head \
			and current_health < int(max_health / 3.0):
		_drop_component().drop_head()
	if current_health == 0:
		die()

func _apply_ash(damage: int, info: Dictionary) -> Dictionary:
	var zombie := get_parent() as ZombieYeti
	if current_health > damage:
		var damage_info := info.duplicate()
		damage_info["damage_type"] = &"normal"
		return take_damage(damage, damage_info)
	if not _drop_component().has_dropped_head and not zombie.has_tag(&"off_ground"):
		_spawn_charred(zombie)
	kill({"corpse_mode": &"remove"})
	return {"hit_layer": &"body"}

# 掉落钻石奖励
func _drop_diamonds() -> void:
	var board := (get_parent() as Entity).context as Board
	if has_dropped_diamonds:
		return
	has_dropped_diamonds = true
	for _index in diamond_count:
		var coin := Global.entity_registry.create(&"diamond", &"classic") as CurrencyCollectible
		board.add_entity(coin)
		var movement_comp := Component.require_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent
		movement_comp.create_from_drop((get_parent() as Node2D).global_position)

func _spawn_charred(zombie: ZombieYeti) -> void:
	ZombieDeathEffects.spawn_charred(zombie, &"zombie_charred")

func _connect_death_animation_signal(zombie: ZombieYeti) -> void:
	if not zombie.death_animation_end.is_connected(_on_death_animation_end):
		zombie.death_animation_end.connect(_on_death_animation_end, CONNECT_ONE_SHOT)

func _on_death_animation_end() -> void:
	corpse_time_left = corpse_hold_time + corpse_fade_time

func _drop_component() -> ZombieYetiDropComponent:
	return Component.require_comp(get_parent(), ZombieYetiDropComponent) as ZombieYetiDropComponent
