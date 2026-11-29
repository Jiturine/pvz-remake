class_name PotatoMineComponent extends Component

const AnimationState = PotatoMine.AnimationState

# 跳后撑杆对应的土豆雷攻击矩形左边界内缩 40px。
const _POST_VAULT_POLE_LEFT_INSET_3D := 40.0 / 80.0

# 正在啃食的僵尸与攻击矩形相隔最多 30px。
const _EATING_TRIGGER_MARGIN_3D := 30.0 / 80.0

const TRIGGER_GIZMO_COLOR := Color(0.1, 0.9, 1.0)

const BLAST_GIZMO_COLOR := Color(1.0, 0.25, 0.1)

## 出土的准备时间
var arming_duration := 15.0

## 出土动画时间
var rise_duration := 1.0

## 爆炸伤害
var damage := 1800

## 原版攻击矩形总宽 55px；Y 轴保留足够的行内检测深度。
var trigger_box := BoxRange3D.from_center_half_extents(
	Vector3(55.0 / 2.0 / 80.0 - 0.5, 0.0, 30.0 / 160.0),
	Vector3(55.0 / 2.0 / 80.0, 0.15, 30.0 / 160.0),
)

## 爆炸半径
var blast_radius_3d := 60.0 / 80.0

## 用于控制闪烁频率的敌人检测范围
var distance_sample_radius_3d := 200.0 / 80.0

var arming_time_left := 15.0

var _exploded := false

var _trigger_gizmo_id := -1

var _blast_gizmo_id := -1

func _ready() -> void:
	var potato := get_parent() as PotatoMine
	potato.rise_finished.connect(_on_rise_finished)
	potato.configure_rise_animation(rise_duration)

func _process(delta: float) -> void:
	var potato := get_parent() as PotatoMine
	if not enabled or not potato.placed or _exploded: return
	match potato.animation_state:
		AnimationState.NOT_READY:
			arming_time_left = maxf(arming_time_left - delta, 0.0)
			if arming_time_left <= 0.0:
				Global.audio_manager.play_sfx(&"dirt_rise")
				potato.set_animation_state(AnimationState.RISE)
		AnimationState.ARMED:
			_update_armed()

func initialize(data: Dictionary) -> void:
	arming_duration = data.get("arming_duration", arming_duration)
	rise_duration = data.get("rise_duration", rise_duration)
	damage = data.get("damage", damage)
	trigger_box = BoxRange3D.from_center_half_extents(
		data.get("trigger_center_offset_3d", trigger_box.get_center()),
		data.get("trigger_half_extents_3d", trigger_box.get_half_extents()),
	)
	blast_radius_3d = data.get("blast_radius_3d", blast_radius_3d)
	distance_sample_radius_3d = data.get("distance_sample_radius_3d", distance_sample_radius_3d)
	arming_time_left = arming_duration
	
func save() -> Dictionary:
	return {
		"arming_duration": arming_duration, "rise_duration": rise_duration,
		"damage": damage, "trigger_half_extents_3d": trigger_box.get_half_extents(),
		"trigger_center_offset_3d": trigger_box.get_center(),
		"blast_radius_3d": blast_radius_3d,
		"distance_sample_radius_3d": distance_sample_radius_3d,
		"arming_time_left": arming_time_left,
	}

func restore(data: Dictionary) -> void:
	initialize(data)
	arming_time_left = data.get("arming_time_left", arming_time_left)

func enter_context(_context: Node) -> void:
	if _trigger_gizmo_id != -1:
		return
	_trigger_gizmo_id = Global.gizmo_manager.add_box(
		self,
		_get_trigger_gizmo_center,
		func() -> Vector3: return trigger_box.get_half_extents(),
		TRIGGER_GIZMO_COLOR,
		&"attack",
	)
	_blast_gizmo_id = Global.gizmo_manager.add_sphere(
		self,
		_get_blast_gizmo_center,
		func() -> float: return blast_radius_3d,
		BLAST_GIZMO_COLOR,
		&"attack",
	)

func exit_context() -> void:
	if _trigger_gizmo_id != -1:
		Global.gizmo_manager.remove(_trigger_gizmo_id)
		_trigger_gizmo_id = -1
	if _blast_gizmo_id != -1:
		Global.gizmo_manager.remove(_blast_gizmo_id)
		_blast_gizmo_id = -1

func _get_trigger_gizmo_center() -> Vector3:
	var potato := get_parent() as PotatoMine
	var position_comp := Component.require_comp(potato, Position3DComponent) as Position3DComponent
	return trigger_box.to_world(position_comp.position_3d, potato.get_mirror_sign() < 0.0).get_center()

func _get_blast_gizmo_center() -> Vector3:
	return (Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).position_3d

func _on_rise_finished() -> void:
	var potato := get_parent() as PotatoMine
	if potato.animation_state != AnimationState.RISE:
		return
	potato.set_animation_state(AnimationState.ARMED)

func _update_armed() -> void:
	var trigger_targets := _find_trigger_targets()
	if not trigger_targets.is_empty():
		_explode(_find_targets(blast_radius_3d))
		return
	var potato := get_parent() as PotatoMine
	var distance_px := _distance_to_closest_target_px()
	var frames := lerpf(3.0, 10.0, clampf((distance_px - 50.0) / 150.0, 0.0, 1.0))
	potato.glow_interval = frames / maxf(potato.armed_time_scale * 12.0 - 2.0, 1.0)

func _find_trigger_targets() -> Array[Entity]:
	var result: Array[Entity] = []
	var pole_box := BoxRange3D.from_axis_ranges(
		trigger_box.bounds.position.x + _POST_VAULT_POLE_LEFT_INSET_3D,
		trigger_box.bounds.end.x,
		trigger_box.bounds.position.y, trigger_box.bounds.end.y,
		trigger_box.bounds.position.z, trigger_box.bounds.end.z,
	)

	# 跳前和跳跃中的撑杆不会触发土豆雷
	# 跳后仅使用左边界内缩 40px 后剩余的 15px 区间，不能再落入下面的普通 55px 检测。
	for entity in _find_targets_in_box(pole_box):
		if _is_post_vault_pole(entity) and _can_trigger(entity):
			result.append(entity)
	if not result.is_empty(): return result

	for entity in _find_targets_in_box(trigger_box):
		if not entity is PoleVaultingZombie and _can_trigger(entity):
			result.append(entity)
	if not result.is_empty(): return result

	# 啃食中的僵尸额外放宽
	var eating_box := BoxRange3D.from_center_half_extents(
		trigger_box.get_center(),
		trigger_box.get_half_extents() + Vector3(_EATING_TRIGGER_MARGIN_3D, 0.0, 0.0),
	)
	for entity in _find_targets_in_box(eating_box):
		var attack_comp := Component.get_comp(entity, ZombieBiteAttackComponent) as ZombieBiteAttackComponent
		if not entity is PoleVaultingZombie and (attack_comp != null and attack_comp.is_biting()) and _can_trigger(entity):
			result.append(entity)
	if not result.is_empty(): return result

	# 跳后撑杆正在啃食时，30px 容差仍以其内缩后的 15px 区间为基准。
	var eating_pole_box := BoxRange3D.from_center_half_extents(
		pole_box.get_center(),
		pole_box.get_half_extents() + Vector3(_EATING_TRIGGER_MARGIN_3D, 0.0, 0.0),
	)
	for entity in _find_targets_in_box(eating_pole_box):
		var attack_comp := Component.get_comp(entity, ZombieBiteAttackComponent) as ZombieBiteAttackComponent
		if _is_post_vault_pole(entity) and (attack_comp != null and attack_comp.is_biting()) and _can_trigger(entity):
			result.append(entity)
	return result

func _can_trigger(entity: Entity) -> bool:
	return not entity.has_tag(&"headless")

func _is_post_vault_pole(entity: Entity) -> bool:
	if not entity is PoleVaultingZombie:
		return false
	var state := (entity as PoleVaultingZombie).animation_state
	return state == PoleVaultingZombie.AnimationState.Walk \
		or state == PoleVaultingZombie.AnimationState.Eat

func _find_targets(radius: float) -> Array[Entity]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	return _find_targets_with_shape(shape, Vector3.ZERO)

func _find_targets_in_box(box: BoxRange3D) -> Array[Entity]:
	var shape := BoxShape3D.new()
	shape.size = box.bounds.size
	return _find_targets_with_shape(shape, box.get_center())

func _find_targets_with_shape(shape: Shape3D, center_offset: Vector3) -> Array[Entity]:
	var board := (get_parent() as Entity).context as Board
	var result: Array[Entity] = []
	var potato := get_parent() as PotatoMine
	var position_comp := Component.require_comp(potato, Position3DComponent) as Position3DComponent
	var origin := position_comp.position_3d + potato.transform_local_offset(center_offset)
	var seen := {}
	for geometry_comp in board.intersect(shape, origin):
		var entity := geometry_comp.get_parent() as Entity
		if not entity or seen.has(entity) or not _can_target(entity): continue
		seen[entity] = true
		result.append(entity)
	return result

func _can_target(entity: Entity) -> bool:
	if not entity is Character:
		return false
	var potato := get_parent() as PotatoMine
	var candidate_character := entity as Character
	if not is_instance_valid(candidate_character) or candidate_character.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(candidate_character, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or candidate_character.faction == potato.faction:
		return false
	# 土豆雷能够引爆地下矿工，普通子弹和植物仍跳过不可索敌目标。
	if candidate_character.has_tag(&"untargetable") and not candidate_character.has_tag(&"underground"):
		return false
	if candidate_character.has_tag(&"airborne"):
		return false
	if candidate_character.has_tag(&"off_ground"):
		return false
	var candidate_position_comp := Component.get_comp(candidate_character, Position3DComponent) as Position3DComponent
	var candidate_board := candidate_character.context as Board
	if candidate_position_comp != null and candidate_board != null \
			and candidate_position_comp.position_3d.x > candidate_board.get_grid_right_boundary():
		return false
	return true

func _distance_to_closest_target_px() -> float:
	var own_position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var closest := 200.0
	for entity in _find_targets(distance_sample_radius_3d):
		var target_position_comp := Component.require_comp(entity, Position3DComponent) as Position3DComponent
		closest = minf(closest, absf(target_position_comp.position_3d.x - own_position_comp.position_3d.x) * 80.0)
	return closest

func _explode(targets: Array[Entity]) -> void:
	var board := (get_parent() as Entity).context as Board
	_exploded = true
	Global.audio_manager.play_sfx(&"potato_mine")
	var potato := get_parent() as PotatoMine
	for entity in targets:
		var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
		health_comp.take_damage(damage, {
			"source": potato,
			"armor_mode": &"hit_front_shield_and_body",
			"corpse_mode": &"remove",
		})
		if entity is Zombie:
			Global.game.achievement_manager.unlock(&"vanilla:spudow")
	var effect := Global.entity_registry.create("potato_mine_explosion") as PotatoMineExplosion
	board.add_effect(effect, potato.global_position)
	board.camera.shake(Vector2(3.0, -4.0), 0.12)
	board.remove_plant_entity(potato)
	potato.queue_free()
