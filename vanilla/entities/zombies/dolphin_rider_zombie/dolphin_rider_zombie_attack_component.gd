class_name DolphinRiderAttackComponent extends ZombieBiteAttackComponent
## 海豚僵尸的攻击组件

## 开始换行的时间（秒）
var garlic_change_row_time := 0.21

## 结束大蒜反应的时间（秒）
var garlic_recover_time := 1.21

var _garlic_reaction_time := -1.0

func _ready() -> void:
	super._ready()
	get_parent().eat_animation_trigger.connect(_on_eat)

func _process(delta: float) -> void:
	if not enabled:
		return
	var zombie := get_parent() as DolphinRiderZombie
	if GameplayQuery.is_dying(zombie) or not GameplayQuery.is_alive(zombie):
		finish_garlic_reaction()
		return
	if _garlic_reaction_time >= 0.0:
		_update_garlic_reaction(delta)
		return
	if zombie.has_tag(&"entering_pool"):
		if zombie.is_attacking:
			_resume_movement_animation()
		_target_entity = null
		return
	_update_biting()

func initialize(data: Dictionary) -> void:
	attack_damage = 50
	query_box = BoxRange3D.from_axis_ranges(
		-45.0 / 80.0, 5.0 / 80.0, 
		-0.15, 0.15, 
		0.0, 110.0 / 80.0,
	)
	super.initialize(data)
	garlic_change_row_time = data.get("garlic_change_row_time", garlic_change_row_time)
	garlic_recover_time = data.get("garlic_recover_time", garlic_recover_time)

func save() -> Dictionary:
	var data := super.save()
	data["garlic_change_row_time"] = garlic_change_row_time
	data["garlic_recover_time"] = garlic_recover_time
	data["garlic_reaction_time"] = _garlic_reaction_time
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	garlic_change_row_time = data["garlic_change_row_time"]
	garlic_recover_time = data["garlic_recover_time"]
	_garlic_reaction_time = data.get("garlic_reaction_time", -1.0)
	add_post_restore(func(_context: RestoreContext) -> void: _restore_garlic_reaction())

func is_biting() -> bool:
	return enabled and get_parent().is_attacking and _garlic_reaction_time < 0.0

## 移动组件只通知是否仍持有海豚，本组件决定对应攻击范围。
func set_dolphin_present(present: bool) -> void:
	var left := -29.0 if present else 30.0
	var width := 70.0 if present else 30.0
	query_box = BoxRange3D.from_axis_ranges(
		(left - 65.0) / 80.0, (left + width - 65.0) / 80.0,
		-0.15, 0.15, 0.0, 110.0 / 80.0,
	)

func finish_garlic_reaction() -> void:
	if _garlic_reaction_time < 0.0:
		return
	var zombie := get_parent() as DolphinRiderZombie
	zombie.remove_animation_timescale_modifier(&"garlic_reaction")
	(Component.require_comp(zombie, DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent).set_blocked(
		&"garlic_reaction", false
	)
	_garlic_reaction_time = -1.0

func _on_eat() -> void:
	var zombie := get_parent() as DolphinRiderZombie
	if not enabled or GameplayQuery.is_dying(zombie) or not GameplayQuery.is_alive(zombie) \
			or _garlic_reaction_time >= 0.0 or zombie.has_tag(&"entering_pool"):
		return
	_bite_current_target()

func _on_bitten_target(target: Character) -> void:
	var board := (get_parent() as Entity).context as Board
	if target.has_tag(&"garlic"):
		_start_garlic_reaction()
	if target.has_tag(&"nut"):
		var marker: Marker2D = get_parent().bite_particle_marker
		var effect_position: Vector2 = marker.global_position if marker else get_parent().global_position
		var particle := Global.entity_registry.create(&"wallnut_eat_small") as WallnutEatSmall
		board.add_effect(particle, effect_position)

func _start_garlic_reaction() -> void:
	if _garlic_reaction_time >= 0.0:
		return
	_garlic_reaction_time = 0.0
	_target_entity = null
	var zombie := get_parent() as DolphinRiderZombie
	zombie.set_animation_timescale_modifier(&"garlic_reaction", 0.0)
	(Component.require_comp(zombie, DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent).set_blocked(
		&"garlic_reaction", true
	)

func _update_garlic_reaction(delta: float) -> void:
	var previous := _garlic_reaction_time
	_garlic_reaction_time += delta
	var zombie := get_parent() as DolphinRiderZombie
	if previous < garlic_change_row_time and _garlic_reaction_time >= garlic_change_row_time:
		zombie.remove_animation_timescale_modifier(&"garlic_reaction")
		(Component.require_comp(zombie, DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent).set_blocked(&"garlic_reaction", false)
		_resume_movement_animation()
		_start_row_change(zombie)
		_play_yuck()
	if _garlic_reaction_time >= garlic_recover_time:
		finish_garlic_reaction()

func _restore_garlic_reaction() -> void:
	if _garlic_reaction_time < 0.0:
		return
	var zombie := get_parent() as DolphinRiderZombie
	var frozen := _garlic_reaction_time < garlic_change_row_time
	(Component.require_comp(zombie, DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent).set_blocked(
		&"garlic_reaction", frozen
	)
	if frozen:
		zombie.set_animation_timescale_modifier(&"garlic_reaction", 0.0)
	else:
		zombie.remove_animation_timescale_modifier(&"garlic_reaction")

func _start_row_change(zombie: Zombie) -> void:
	var movement_comp := Component.require_comp(zombie, DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent
	movement_comp.move_to_adjacent_row(100.0 / 80.0)

func _can_attack_target(zombie: Zombie, target: Character) -> bool:
	var required_comp := Component.require_comp(zombie, DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent
	return required_comp.can_attack_target(target)

func _resume_movement_animation() -> void:
	var movement_comp := Component.require_comp(get_parent(), DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent
	movement_comp.resume_movement_animation()

func _update_biting() -> void:
	var zombie := get_parent() as DolphinRiderZombie
	if _is_current_target_valid(zombie):
		if _try_use_ladder(_target_entity):
			_target_entity = null
			return
		_retarget_to_preferred_plant_layer()
		(get_parent() as DolphinRiderZombie).start_attack()
		return
	_target_entity = null

	var target := _detect_target()
	if target:
		if _try_use_ladder(target):
			return
		(get_parent() as DolphinRiderZombie).start_attack()
		_target_entity = target
	elif zombie.is_attacking:
		_resume_movement_animation()
		_target_entity = null

# 梯子接管移动时放弃啃咬，明确依赖本类移动组件。
func _try_use_ladder(target: Character) -> bool:
	var movement_comp := Component.require_comp(get_parent(), DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent
	return movement_comp.yield_to_ladder(target)
