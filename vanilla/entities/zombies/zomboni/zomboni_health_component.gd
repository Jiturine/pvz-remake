class_name ZomboniHealthComponent extends HealthComponent
## 冰车僵尸的生命组件

## 扎胎后车身保留的时间（秒）
var flat_tire_death_time := 2.8

## 血量临界值
var dying_health := 200

var flat_tires := false
var death_time_left := 0.0
var wheelie_variant := 0
var damage_stage := 0

## 尚未扣除的临界损坏伤害，随存档保存。
var _dying_damage_progress := 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if flat_tires:
		death_time_left -= delta
		if death_time_left <= 0.0:
			_spawn_explosion(wheelie_variant)
			Global.audio_manager.play_sfx(&"explosion")
			get_parent().queue_free()
		return
	if not is_dying():
		return
	_update_dying(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	flat_tire_death_time = data.get("flat_tire_death_time", flat_tire_death_time)
	dying_health = data.get("dying_health", dying_health)

func save() -> Dictionary:
	var data := super.save()
	data["flat_tire_death_time"] = flat_tire_death_time
	data["dying_health"] = dying_health
	data["flat_tires"] = flat_tires
	data["death_time_left"] = death_time_left
	data["wheelie_variant"] = wheelie_variant
	data["damage_stage"] = damage_stage
	data["_dying_damage_progress"] = _dying_damage_progress
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	flat_tire_death_time = data.get("flat_tire_death_time", flat_tire_death_time)
	dying_health = data.get("dying_health", dying_health)
	flat_tires = data.get("flat_tires", false)
	death_time_left = data.get("death_time_left", 0.0)
	wheelie_variant = data.get("wheelie_variant", 0)
	damage_stage = data.get("damage_stage", 0)
	_dying_damage_progress = data.get("_dying_damage_progress", 0.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		(get_parent() as Zomboni).apply_damage_stage(damage_stage)
	)

func is_dying() -> bool:
	return current_health > 0 and current_health < dying_health

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if damage <= 0 or current_health <= 0:
		return {}
	if info.get("damage_type", &"normal") == &"ash" and damage >= current_health:
		var zomboni := get_parent() as Zomboni
		ZombieDeathEffects.spawn_charred(zomboni, &"zomboni_charred")
		current_health = 0
		health_changed.emit()
		zomboni.queue_free()
		return {"hit_layer": &"body"}
	Global.audio_manager.play_sfx(&"shield_hit")
	damage_highlight_timer = damage_highlight_time
	var by_spike: bool = info.get("damage_type", &"normal") == &"spike"
	# 地刺直接触发扎胎死亡，不受车辆当前血量或生命上限限制
	current_health = 0 if by_spike else maxi(0, current_health - damage)
	_update_damage_stage()
	if current_health == 0:
		die(by_spike)
	health_changed.emit()
	return {"hit_layer": &"body"}

## 地刺触发扎胎停驶；普通致死伤害直接爆炸，烧毁由独立灰烬分支处理。
func die(by_spike := false) -> void:
	var zomboni := get_parent() as Zomboni
	if flat_tires or zomboni.is_queued_for_deletion():
		return
	current_health = 0
	if zomboni.shadow:
		zomboni.shadow.hide()
	if not by_spike:
		_spawn_explosion(0)
		Global.audio_manager.play_sfx(&"explosion")
		zomboni.queue_free()
		return
	flat_tires = true
	death_time_left = flat_tire_death_time
	wheelie_variant = 1 if randf() < 0.25 and _screen_x() < 600.0 else 0
	zomboni.play_wheelie(wheelie_variant)
	_spawn_effect(&"zomboni_tire", zomboni.tire_effect_marker.global_position)
	Global.audio_manager.play_sfx(&"tire_pop")
	if wheelie_variant == 0:
		(get_parent() as Zomboni).start_damage_smoke()

## 割草机直接触发车辆爆炸
func be_mowed() -> void:
	if current_health <= 0:
		return
	current_health = 0
	die(false)
	health_changed.emit()

func _update_dying(delta: float) -> void:
	_dying_damage_progress += delta * 20.0
	var damage := int(_dying_damage_progress + 1e-9)
	if damage <= 0:
		return
	_dying_damage_progress = maxf(_dying_damage_progress - damage, 0.0)
	current_health = maxi(current_health - damage, 0)
	health_changed.emit()
	if current_health == 0:
		die(false)

func _update_damage_stage() -> void:
	var next_stage := 0
	if current_health <= max_health / 3:
		next_stage = 2
	elif current_health <= max_health * 2 / 3:
		next_stage = 1
	if next_stage == damage_stage:
		return
	damage_stage = next_stage
	var zomboni := get_parent() as Zomboni
	zomboni.apply_damage_stage(damage_stage)
	if damage_stage == 2:
		zomboni.start_damage_smoke()

func _spawn_explosion(variant: int) -> void:
	var board := (get_parent() as Entity).context as Board
	var zomboni := get_parent() as Zomboni
	var explosion := Global.entity_registry.create(&"zomboni_explosion") as ZomboniExplosion
	if explosion == null:
		return
	explosion.variant = variant
	var world_position := zomboni.explosion_effect_marker.global_position
	board.add_effect(explosion, world_position)

func _spawn_effect(entity_id: StringName, world_position: Vector2) -> void:
	var board := (get_parent() as Entity).context as Board
	var effect := Global.entity_registry.create(entity_id) as Node2D
	board.add_effect(effect, world_position)

func _screen_x() -> float:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	return board.coord_3d_to_2d(position_comp.position_3d).x
