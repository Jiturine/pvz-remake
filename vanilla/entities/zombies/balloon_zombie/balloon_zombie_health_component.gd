class_name BalloonZombieHealthComponent extends HealthComponent
## 气球僵尸生命组件

## 死亡动画结束后，尸体保留的时间（秒）。
var corpse_hold_time := 0.9

## 尸体淡出直至移除的时间（秒）。
var corpse_fade_time := 0.1

## 气球剩余耐久，飞行时优先承受伤害；溢出不传给本体。
var flying_health := 20

## 手臂是否已掉落。

## 头部是否已掉落。

## 尚未扣除的流血伤害（不足 1 点），随存档保存。
var _dying_damage_progress := 0.0

## 负数表示死亡动画尚未结束；结束后依次等待和淡出。
var corpse_time_left := -1.0

func _process(delta: float) -> void:
	super._process(delta)
	if is_dying():
		_update_dying(delta)
	corpse_time_left = ZombieDeathEffects.update_corpse(
		get_parent() as Zombie, corpse_time_left, delta, corpse_fade_time,
	)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	flying_health = data.get("flying_health", flying_health)
	corpse_hold_time = data.get("corpse_hold_time", corpse_hold_time)
	corpse_fade_time = data.get("corpse_fade_time", corpse_fade_time)

func save() -> Dictionary:
	var data := super.save()
	data["corpse_hold_time"] = corpse_hold_time
	data["corpse_fade_time"] = corpse_fade_time
	data.merge({
		"flying_health": flying_health,
		"_drop_component().has_dropped_arm": _drop_component().has_dropped_arm,
		"_drop_component().has_dropped_head": _drop_component().has_dropped_head,
		"_dying_damage_progress": _dying_damage_progress,
		"corpse_time_left": corpse_time_left,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	corpse_hold_time = data["corpse_hold_time"]
	corpse_fade_time = data["corpse_fade_time"]
	flying_health = data.get("flying_health", 20)
	_dying_damage_progress = data.get("_dying_damage_progress", 0.0)
	corpse_time_left = data.get("corpse_time_left", -1.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		var zombie := get_parent() as BalloonZombie
		if current_health == 0 and corpse_time_left < 0.0:
			_connect_death_end(zombie)
	)

func is_dying() -> bool:
	return current_health > 0 and _drop_component().has_dropped_head

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if current_health <= 0:
		return {}
	var zombie := get_parent() as BalloonZombie
	if zombie.animation_state == BalloonZombie.AnimationState.Idle and flying_health > 0:
		flying_health = maxi(flying_health - damage, 0)
		if flying_health == 0:
			(Component.require_comp(zombie, BalloonZombieMovementComponent) as BalloonZombieMovementComponent).land()
		return {"hit_layer": &"balloon"}
	return super.take_damage(damage, info)

func die(with_animation: bool = true) -> void:
	current_health = 0
	var zombie := get_parent() as BalloonZombie
	if not with_animation:
		zombie.queue_free()
		return
	zombie.shadow.hide()
	zombie.start_die()
	_connect_death_end(zombie)

func be_mowed() -> void:
	var zombie := get_parent() as BalloonZombie
	# 本项目小推车只能击杀落地气球；直接调用入口也遵守这条规则。
	if zombie.has_tag(&"airborne"):
		return
	if zombie.is_mowed or current_health <= 0:
		return
	current_health = 0
	zombie.shadow.hide()
	zombie.start_mowed()
	_connect_death_end(zombie)
	health_changed.emit()

func _update_dying(delta: float) -> void:
	var damage_per_second := 20.0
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

func _connect_death_end(zombie: BalloonZombie) -> void:
	if not zombie.death_animation_end.is_connected(_on_death_animation_end):
		zombie.death_animation_end.connect(_on_death_animation_end, CONNECT_ONE_SHOT)

func _on_death_animation_end() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BalloonZombie
	if zombie.is_mowed:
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
			_drop_component().drop_head({"position_3d": point, "velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(190.0, 220.0))) * 4.125, "spin_end_ratio": 0.3})
	corpse_time_left = corpse_hold_time + corpse_fade_time

func _drop_component() -> BalloonZombieDropComponent:
	return Component.require_comp(get_parent(), BalloonZombieDropComponent) as BalloonZombieDropComponent
