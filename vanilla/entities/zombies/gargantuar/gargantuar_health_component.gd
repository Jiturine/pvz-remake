class_name GargantuarHealthComponent extends HealthComponent
## 巨人僵尸的生命组件

## 死亡动画结束后，尸体保留的时间（秒）
var corpse_hold_time := 0.9

## 尸体淡出直至移除的时间（秒）
var corpse_fade_time := 0.1

## 负数表示死亡动画尚未结束；结束后依次等待和淡出。
var corpse_time_left := -1.0

func _ready() -> void:
	_apply_damage_visuals()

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
		var zombie := get_parent() as Gargantuar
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

func die(with_animation: bool = true) -> void:
	current_health = 0
	var zombie := get_parent() as Gargantuar
	if not with_animation:
		zombie.queue_free()
		return
	if zombie.shadow:
		zombie.shadow.hide()
	zombie.start_die()
	Global.audio_manager.play_sfx(&"gargantuar_death")
	_connect_death_animation_signal(zombie)

func be_mowed() -> void:
	var zombie := get_parent() as Gargantuar
	if current_health <= 0:
		return
	current_health = 0
	zombie.exit_context()
	zombie.queue_free()

func _on_health_changed(info: Dictionary = {}) -> void:
	if current_health == 0 and info.get("corpse_mode", &"normal") == &"remove":
		die(false)
		return
	_apply_damage_visuals()
	if current_health == 0:
		die()

func _apply_damage_visuals() -> void:
	var stage := 2 if current_health < max_health / 3.0 else 1 if current_health < max_health * 2.0 / 3.0 else 0
	(get_parent() as Gargantuar).apply_damage_stage(stage)

func _apply_ash(damage: int, info: Dictionary) -> Dictionary:
	var zombie := get_parent() as Gargantuar
	if current_health > damage:
		var damage_info := info.duplicate()
		damage_info["damage_type"] = &"normal"
		return take_damage(damage, damage_info)
	if not zombie.has_tag(&"off_ground"):
		_spawn_charred(zombie)
	current_health = 0
	health_changed.emit()
	zombie.queue_free()
	return {"hit_layer": &"body"}

func _spawn_charred(zombie: Gargantuar) -> void:
	ZombieDeathEffects.spawn_charred(zombie, &"gargantuar_charred")

func _connect_death_animation_signal(zombie: Gargantuar) -> void:
	if not zombie.death_animation_end.is_connected(_on_death_animation_end):
		zombie.death_animation_end.connect(_on_death_animation_end, CONNECT_ONE_SHOT)

func _on_death_animation_end() -> void:
	corpse_time_left = corpse_hold_time + corpse_fade_time
