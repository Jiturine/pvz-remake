@abstract class_name ZombieBiteAttackComponent extends AttackComponent
## 一般僵尸的啃咬组件基类

## 攻击碰撞箱
var query_box: BoxRange3D:
	set(value):
		query_box = value
		if _query_shape != null:
			_query_shape.size = query_box.bounds.size

## 攻击碰撞箱与植物碰撞箱要求重叠的距离
var required_overlap := 20.0 / 80.0

var _query_shape: BoxShape3D

var _target_entity: Character

var _attack_gizmo_id := -1

func _ready() -> void:
	_query_shape = BoxShape3D.new()
	_query_shape.size = query_box.bounds.size

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	required_overlap = data.get("required_overlap", required_overlap)
	query_box = data.get("query_box", query_box)

func save() -> Dictionary:
	var data := super.save()
	data["query_center"] = query_box.get_center()
	data["query_half_extents"] = query_box.get_half_extents()
	data["required_overlap"] = required_overlap
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	required_overlap = data.get("required_overlap", required_overlap)
	query_box = BoxRange3D.from_center_half_extents(data["query_center"], data["query_half_extents"])

@abstract func is_biting() -> bool

@abstract func _resume_movement_animation() -> void

## 外部玩法接管移动时，结束当前啃咬并恢复本类的行走动作。
func stop_biting() -> void:
	_target_entity = null
	if get_parent().is_attacking and GameplayQuery.is_alive(get_parent() as Zombie):
		_resume_movement_animation()

func enter_context(_context: Node) -> void:
	if _attack_gizmo_id != -1:
		return
	var entity := get_parent()
	_attack_gizmo_id = Global.gizmo_manager.add_box(
		entity,
		_get_attack_gizmo_center,
		_get_attack_gizmo_half_extents,
		func(): return Color.RED,
		&"attack",
	)

func exit_context() -> void:
	if _attack_gizmo_id != -1:
		Global.gizmo_manager.remove(_attack_gizmo_id)
		_attack_gizmo_id = -1

## 啃咬反应
func _on_bitten_target(_target: Character) -> void:
	pass

func _play_chomp_sound(target: Character) -> void:
	var zombie := get_parent() as Zombie
	if zombie.faction == Character.Faction.Plant or target.has_tag(&"soft_chomp"):
		Global.audio_manager.play_sfx(&"chompsoft")
	else:
		Global.audio_manager.play_sfx(&"chomp")

## 按场上僵尸数量限制恶心音效
func _play_yuck() -> void:
	var board := (get_parent() as Entity).context as Board
	var count := board.get_entities(&"zombie").size()
	if count <= 5 or (count <= 10 and randi_range(0, 1) == 0):
		Global.audio_manager.play_sfx(&"yuck" if randi_range(0, 1) == 0 else &"yuck2")

func _is_current_target_valid(zombie: Zombie) -> bool:
	if not is_instance_valid(_target_entity) or not _target_entity.is_inside_tree():
		return false
	if _target_entity == zombie or _target_entity.faction == zombie.faction:
		return false
	if _target_entity.has_tag(&"untargetable"):
		return false
	if not _can_attack_target(zombie, _target_entity):
		return false
	if not GameplayQuery.is_alive(_target_entity):
		return false
	if _target_entity is Zombie:
		var target_zombie := _target_entity as Zombie
		if GameplayQuery.is_dying(target_zombie):
			return false
	return true

## 具体攻击组件明确查询自身依赖；普通类型没有额外的目标约束。
func _can_attack_target(_zombie: Zombie, _target: Character) -> bool:
	return true

# 原版 TOPPLANT_EATING_ORDER：Pumpkin -> Normal -> UnderPlant。
# 只允许同一格的更高层接管当前目标，不会被附近新出现的其他植物抢走锁定。

func _retarget_to_preferred_plant_layer() -> void:
	if not is_instance_valid(_target_entity) or not _target_entity is Plant:
		return
	var board := (get_parent() as Entity).context as Board
	var coord: Variant = board.find_plant_grid_coord(_target_entity as Plant)
	if coord == null:
		return
	var preferred := _preferred_plant_at(board, coord)
	if preferred:
		_target_entity = preferred

func _preferred_plant_at(board: Board, coord: Vector2i) -> Plant:
	for slot in [&"shell", &"main", &"bottom"]:
		var plant := board.get_plant(coord, slot)
		if plant and not plant.has_tag(&"untargetable") and GameplayQuery.is_alive(plant):
			return plant
	return null

# 通过场地统一形状查询检测当前朝向上的敌对 Character。
func _detect_target() -> Character:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as Zombie
	var pos_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent

	var query_center := query_box.to_world(
		pos_comp.position_3d, zombie.get_mirror_sign() < 0.0,
	).get_center()

	var fallback: Character
	for geo_comp in board.intersect(_query_shape, query_center):
		if not _has_required_horizontal_overlap(geo_comp, query_center):
			continue
		var hit_parent := geo_comp.get_parent() as Character
		if hit_parent == null or hit_parent == zombie or hit_parent.faction == zombie.faction:
			continue
		# 某些战场角色需要 Geometry 参与空间查询，但不是僵尸的啃食目标。
		if hit_parent.has_tag(&"untargetable"):
			continue
		if not _can_attack_target(zombie, hit_parent):
			continue
		if GameplayQuery.is_alive(hit_parent) \
				and not (hit_parent is Zombie and GameplayQuery.is_dying((hit_parent as Zombie))):
			if hit_parent is Plant:
				var coord: Variant = board.find_plant_grid_coord(hit_parent as Plant)
				if coord != null:
					var preferred := _preferred_plant_at(board, coord)
					if preferred != hit_parent:
						continue
			if fallback == null:
				fallback = hit_parent

	return fallback

func _get_attack_gizmo_center() -> Vector3:
	var zombie: Variant = get_parent()
	var pos_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	return query_box.to_world(
		pos_comp.position_3d, (zombie as Zombie).get_mirror_sign() < 0.0,
	).get_center()

func _get_attack_gizmo_half_extents() -> Vector3:
	return query_box.get_half_extents()

# 查询盒保留原版攻击矩形的完整宽度
func _has_required_horizontal_overlap(geometry_comp: GeometryComponent, query_origin: Vector3) -> bool:
	var target_half_width := 0.0
	if geometry_comp.shape is BoxShape3D:
		target_half_width = (geometry_comp.shape as BoxShape3D).size.x * 0.5
	elif geometry_comp.shape is SphereShape3D:
		target_half_width = (geometry_comp.shape as SphereShape3D).radius
	else:
		return true
	var query_half_width := query_box.get_half_extents().x
	var target_center_x := geometry_comp.get_center_3d().x
	var overlap := minf(
		query_origin.x + query_half_width,
		target_center_x + target_half_width,
	) - maxf(
		query_origin.x - query_half_width,
		target_center_x - target_half_width,
	)
	return overlap + 0.00001 >= required_overlap

## 结算动画触发；能否攻击由具体子类判断
func _bite_current_target() -> void:
	if not enabled:
		return
	if is_instance_valid(_target_entity):
		_retarget_to_preferred_plant_layer()
	else:
		_target_entity = _detect_target()
	if _target_entity == null:
		return
	var zombie := get_parent() as Zombie
	if _target_entity == zombie or _target_entity.faction == zombie.faction or not GameplayQuery.is_alive(_target_entity):
		_target_entity = null
		return
	var health_comp := Component.require_comp(_target_entity, HealthComponent) as HealthComponent
	var result := health_comp.take_damage(attack_damage, {"source": zombie, "damage_type": &"eat"})
	if result.get("attack_consumed", false):
		return
	_play_chomp_sound(_target_entity)
	if not GameplayQuery.is_alive(_target_entity):
		Global.audio_manager.play_sfx(&"gulp")
	_on_bitten_target(_target_entity)
