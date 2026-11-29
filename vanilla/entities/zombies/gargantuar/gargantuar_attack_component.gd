class_name GargantuarAttackComponent extends AttackComponent
## 巨人僵尸的砸击组件

var query_box := BoxRange3D.from_center_half_extents(
	Vector3(-14.5 / 80.0, 0.0, 39.0 / 40.0),
	Vector3(89.0 / 160.0, 0.15, 154.0 / 160.0),
):
	set(value):
		query_box = value
		if _query_shape != null:
			_query_shape.size = query_box.bounds.size

var _query_shape: BoxShape3D
var _target: Character

func _ready() -> void:
	_query_shape = BoxShape3D.new()
	_query_shape.size = query_box.bounds.size
	var gargantuar := get_parent() as Gargantuar
	gargantuar.smash_animation_trigger.connect(_apply_smash)
	gargantuar.smash_animation_end.connect(_finish_action)

func _process(_delta: float) -> void:
	if not enabled:
		return
	var gargantuar := get_parent() as Gargantuar
	if not GameplayQuery.is_alive(gargantuar) or gargantuar.animation_state != Gargantuar.AnimationState.Walk:
		return
	_target = _detect_target()
	if _target:
		gargantuar.start_smash()
		Global.audio_manager.play_sfx(&"low_groan")

func initialize(data: Dictionary) -> void:
	attack_damage = 500
	super.initialize(data)
	query_box = data.get("query_box", query_box)

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"query_center": query_box.get_center(),
		"query_half_extents": query_box.get_half_extents(),
		"target_id": _target.ensure_persistent_id() if is_instance_valid(_target) else 0,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	query_box = BoxRange3D.from_center_half_extents(data["query_center"], data["query_half_extents"])
	add_post_restore(func(context: RestoreContext) -> void:
		_target = context.find_entity(data["target_id"]) as Character
	)

func _detect_target() -> Character:
	var board := (get_parent() as Entity).context as Board
	var gargantuar := get_parent() as Gargantuar
	var position_comp := Component.require_comp(gargantuar, Position3DComponent) as Position3DComponent
	var center := query_box.to_world(position_comp.position_3d, gargantuar.get_mirror_sign() < 0.0).get_center()
	for geometry_comp in board.intersect(_query_shape, center):
		var target := geometry_comp.get_parent() as Character
		if target and target != gargantuar and GameplayQuery.is_alive(target) and target.faction != gargantuar.faction \
				and not target.has_tag(&"airborne"):
			var movement_comp := Component.require_comp(gargantuar, GargantuarMovementComponent) as GargantuarMovementComponent
			if movement_comp.yield_to_ladder(target):
				return null
			return target
	return null

func _apply_smash() -> void:
	var board := (get_parent() as Entity).context as Board
	var gargantuar := get_parent() as Gargantuar
	if not enabled or not GameplayQuery.is_alive(gargantuar) or gargantuar.animation_state != Gargantuar.AnimationState.Smash or gargantuar.get_current_animation_info().delta <= 0.0:
		return
	# 锤子落地即震动，目标在挥击期间消失也仍保留落地表现。
	board.camera.shake(Vector2(0, 3), 0.12)
	Global.audio_manager.play_sfx(&"gargantuar_thump")
	if not is_instance_valid(_target):
		_target = _detect_target()
	if _target == null or not GameplayQuery.is_alive(_target) or _target.faction == gargantuar.faction or _target.has_tag(&"airborne"):
		return
	var health_comp := Component.get_comp(_target, HealthComponent) as HealthComponent
	if health_comp == null:
		return
	if _target is Zombie:
		health_comp.take_damage(attack_damage, {"source": get_parent()})
	else:
		var coord: Variant = board.find_plant_grid_coord(_target as Plant)
		if coord != null:
			for plant in board.get_plants_at(coord):
				if plant.has_tag(&"airborne"):
					continue
				var plant_health_comp := Component.get_comp(plant, HealthComponent) as HealthComponent
				if plant_health_comp:
					plant_health_comp.squish(get_parent())

func _finish_action() -> void:
	var gargantuar := get_parent() as Gargantuar
	if not GameplayQuery.is_alive(gargantuar) or gargantuar.animation_state != Gargantuar.AnimationState.Smash:
		return
	gargantuar.start_walk()
	_target = null
