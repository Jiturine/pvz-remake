class_name CatapultZombieHealthComponent extends HealthComponent
## 管理投石车僵尸的生命组件

## 扎胎后保留车身的时间（秒），结束后爆炸并移除。
var flat_tire_death_time := 2.8

var flat_tires := false
var death_time_left := 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if flat_tires:
		death_time_left -= delta
		if death_time_left <= 0.0:
			_spawn_explosion()
			get_parent().queue_free()
		return

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	flat_tire_death_time = data.get("flat_tire_death_time", flat_tire_death_time)

func save() -> Dictionary:
	var data := super.save()
	data["flat_tire_death_time"] = flat_tire_death_time
	data["flat_tires"] = flat_tires
	data["death_time_left"] = death_time_left
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	flat_tire_death_time = data["flat_tire_death_time"]
	flat_tires = data.get("flat_tires", false)
	death_time_left = data.get("death_time_left", 0.0)

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if damage <= 0 or current_health <= 0:
		return {}
	if info.get("damage_type", &"normal") == &"ash" and damage >= current_health:
		var zombie := get_parent() as CatapultZombie
		ZombieDeathEffects.spawn_charred(zombie, &"catapult_charred")
		current_health = 0
		health_changed.emit()
		zombie.queue_free()
		return {"hit_layer": &"body"}
	damage_highlight_timer = damage_highlight_time
	var by_spike: bool = info.get("damage_type", &"normal") == &"spike"
	# 地刺直接触发扎胎死亡，不受车辆当前血量或生命上限限制。
	current_health = 0 if by_spike else maxi(current_health - damage, 0)
	if current_health == 0:
		die(by_spike)
	# 死亡分支先将生命值归零，再通知关卡旁观者。
	health_changed.emit()
	return {"hit_layer": &"body"}

func die(by_spike := false) -> void:
	var zombie := get_parent() as CatapultZombie
	if flat_tires or zombie.is_queued_for_deletion():
		return
	current_health = 0
	if not by_spike:
		_spawn_explosion()
		zombie.queue_free()
		return
	flat_tires = true
	death_time_left = flat_tire_death_time
	zombie.start_flat_tire_animation()
	_spawn_effect(&"zomboni_tire", zombie.tire_effect_marker.global_position)
	(get_parent() as CatapultZombie).start_damage_smoke()
	Global.audio_manager.play_sfx(&"tire_pop")

## 碾压直接触发车辆爆炸；与地刺扎胎死亡分开。
func be_mowed() -> void:
	if current_health <= 0:
		return
	current_health = 0
	die(false)
	health_changed.emit()

func _on_health_changed(info: Dictionary = {}) -> void:
	if current_health > 0:
		return
	if info.get("corpse_mode", &"normal") == &"remove":
		get_parent().queue_free()
	else:
		die()

func _spawn_explosion() -> void:
	var zombie := get_parent() as CatapultZombie
	_spawn_effect(&"catapult_explosion", zombie.explosion_effect_marker.global_position)
	Global.audio_manager.play_sfx(&"explosion")

func _spawn_effect(entity_id: StringName, world_position: Vector2) -> void:
	var board := (get_parent() as Entity).context as Board
	var effect := Global.entity_registry.create(entity_id) as Node2D
	board.add_effect(effect, world_position)
