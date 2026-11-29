class_name BalloonZombieMovementComponent extends ZombieGroundMovementComponent
## 气球僵尸的飞行、爆球落地等移动功能组件

const _BLOW_SPEED := 10.0 * 100.0 / 80.0

const _BLOW_EXIT_MARGIN := 130.0 / 80.0

# 飞行期间的受击范围
const FLYING_GEOMETRY_BOTTOM := 80.0 / 80.0
const FLYING_GEOMETRY_TOP := 140.0 / 80.0

## 飞行时根节点的离地高度（格）。
var flying_altitude := 4.0 / 80.0

## 飞行与行走共用一次速度抽样，直接位移按每秒 100 tick 换算。
var flying_speed: float:
	get:
		return speed * 100.0 / 47.0

# 被三叶草吹走后持续生效，不依赖三叶草是否仍在场上
var _blowing_away := false

var _water_active := false

func _init() -> void:
	speed_range = Vector2(0.23, 0.37) * 47.0 / 80.0

func _ready() -> void:
	var zombie := get_parent() as BalloonZombie
	zombie.animation_pop_end.connect(_on_pop_end)
	if not zombie.is_restoring and zombie.animation_state == BalloonZombie.AnimationState.Idle:
		zombie.add_tag(&"flying")
		zombie.add_tag(&"airborne")
	if speed < 0.0:
		_initialize_speed()
	else:
		_update_animation_speed()

func _process(delta: float) -> void:
	var zombie := get_parent() as BalloonZombie
	# 爆球后实际高度独立下降；途中死亡也继续落地，不等待动画结束。
	if zombie.animation_state in [BalloonZombie.AnimationState.Pop, BalloonZombie.AnimationState.Death] \
			and zombie.has_tag(&"airborne") and not zombie.has_tag(&"flying"):
		var board := zombie.context as Board
		var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		position_comp.position_3d.z = move_toward(position_comp.position_3d.z,
			board.get_ground_z(position_comp.position_3d), 100.0 / 80.0 * delta)
		position_comp.calc_position_2d()
	if not enabled or not GameplayQuery.is_alive(get_parent() as BalloonZombie):
		return
	_process_balloon(delta)
	_process_ground_movement(delta)
	_update_water(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	flying_altitude = data.get("flying_altitude", flying_altitude)

func save() -> Dictionary:
	var data := super.save()
	data["flying_altitude"] = flying_altitude
	data["water_active"] = _water_active
	data["blowing_away"] = _blowing_away
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	flying_altitude = data["flying_altitude"]
	_blowing_away = data.get("blowing_away", false)
	_water_active = data.get("water_active", false)
	add_post_restore(func(_context: RestoreContext) -> void: _update_water(0.0))

## 受击爆球后落地；Pop 结束前仍保留空中碰撞范围。
func land() -> void:
	var zombie := get_parent() as BalloonZombie
	if zombie.animation_state != BalloonZombie.AnimationState.Idle:
		return
	zombie.pop_balloon()
	zombie.remove_tag(&"flying")
	Global.audio_manager.play_sfx(&"balloon_pop")

## 仅仍在飞行且未进入死亡过程的气球可以被吹走。
func blow_away() -> void:
	var zombie := get_parent() as BalloonZombie
	if GameplayQuery.is_alive(zombie) and not GameplayQuery.is_dying(zombie) and zombie.has_tag(&"flying"):
		_blowing_away = true

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	var zombie := get_parent() as BalloonZombie
	if zombie.is_restoring:
		return
	Global.audio_manager.play_sfx(&"ballooninflate")
	if zombie.animation_state == BalloonZombie.AnimationState.Idle:
		var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		position_comp.position_3d.z = board.get_ground_z(position_comp.position_3d) + flying_altitude
		position_comp.shadow_surface_z = board.get_ground_z(position_comp.position_3d)
	_update_geometry()

## 只有落地后的行走和啃咬阶段可以索敌。
func can_attack_target(_target: Character) -> bool:
	return (get_parent() as BalloonZombie).animation_state in [BalloonZombie.AnimationState.Walk, BalloonZombie.AnimationState.Eat]

func resume_movement_animation() -> void:
	if can_attack_target(null):
		(get_parent() as BalloonZombie).start_walk()

## 仅落地后的行走动画使用根位移倍率。
func _update_animation_speed() -> void:
	var character := get_parent() as Character
	var base_speed := _get_animation_ground_speed(&"Walk")
	if base_speed <= 0.0:
		return
	var time_scale := speed / base_speed / root_motion_animation_scale
	character.animation_tree.set(&"parameters/StateMachine/Walk/TimeScale/scale", time_scale)

func _process_ground_movement(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BalloonZombie
	_update_row_change(delta)
	if not zombie.animation_tree.active or zombie.animation_state != BalloonZombie.AnimationState.Walk:
		return
	var ground_offset_2d: float = zombie.sample_ground_motion([&"Walk"], zombie.ground_node)
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(ground_offset_2d)
	if _ladder_phase == LadderPhase.None:
		if not _water_active and not board.is_in_water(position_comp.position_3d):
			position_comp.snap_to_ground()
	else:
		_update_ladder_motion(delta, position_comp, zombie.direction)
	position_comp.calc_position_2d()
	if zombie.faction == Character.Faction.Plant \
			and position_comp.position_3d.x > board.get_grid_right_boundary():
		zombie.queue_free()

func _update_row_change(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not is_changing_row():
		return
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	_advance_row_change(delta, position_comp)
	if not _water_active and not board.is_in_water(position_comp.position_3d):
		position_comp.snap_to_ground()

func _update_water(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as Zombie
	
	if delta > 0.0 and (not enabled or not GameplayQuery.is_alive(zombie)):
		return
	if zombie.has_tag(&"off_ground") or zombie.has_tag(&"airborne"):
		(Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent).clear_clip()
		zombie.clear_water_clip()
		return
	if (zombie as BalloonZombie).animation_state in [BalloonZombie.AnimationState.Idle, BalloonZombie.AnimationState.Pop]:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if not board:
		return
	var in_water := board.is_in_water(position_comp.position_3d)
	if delta > 0.0 and not zombie.is_restoring and in_water and not _water_active:
		_spawn_pool_splash()
		Global.audio_manager.play_sfx(&"zombie_splash")
	if not in_water and not _water_active:
		return
	var surface := board.get_water_surface_z(position_comp.position_3d)
	var depth := 40.0 / 80.0 * zombie.visual_scale
	var target_z := surface - depth if in_water else board.get_ground_z(position_comp.position_3d)
	position_comp.position_3d.z = move_toward(position_comp.position_3d.z, target_z, depth / 0.4 * delta)
	_water_active = in_water or not is_equal_approx(position_comp.position_3d.z, target_z)
	position_comp.shadow_surface_z = surface
	position_comp.calc_position_2d()
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	if _water_active:
		geometry_comp.clip_bottom(surface - position_comp.position_3d.z)
		var point := position_comp.position_3d
		point.z = surface
		zombie.set_water_visual(board.coord_3d_to_2d(point).y + zombie.get_water_clip_offset_y())
	else:
		geometry_comp.clear_clip()
		zombie.set_water_visual(NAN)

func _process_balloon(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BalloonZombie
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if _blowing_away:
		position_comp.position_3d.x += _BLOW_SPEED * delta
		if position_comp.position_3d.x > board.get_grid_right_boundary() + _BLOW_EXIT_MARGIN:
			(Component.require_comp(zombie, HealthComponent) as HealthComponent).current_health = 0
			zombie.queue_free()
			return
	if zombie.animation_state != BalloonZombie.AnimationState.Idle:
		if _blowing_away:
			position_comp.calc_position_2d()
		return
	position_comp.position_3d.x -= flying_speed * delta
	position_comp.position_3d.z = board.get_ground_z(position_comp.position_3d) + flying_altitude
	position_comp.shadow_surface_z = board.get_ground_z(position_comp.position_3d)
	position_comp.calc_position_2d()

func _update_geometry() -> void:
	var zombie := get_parent() as BalloonZombie
	var geometry_comp := Component.require_comp(zombie, BoxGeometryComponent) as BoxGeometryComponent
	var flying := zombie.animation_state in [BalloonZombie.AnimationState.Idle, BalloonZombie.AnimationState.Pop]
	var bottom := FLYING_GEOMETRY_BOTTOM - flying_altitude if flying else 0.0
	var top := FLYING_GEOMETRY_TOP - flying_altitude if flying else 90.0 / 80.0
	geometry_comp.offset_3d.z = (bottom + top) * 0.5
	geometry_comp.half_extents.z = (top - bottom) * 0.5
	(geometry_comp.shape as BoxShape3D).size = geometry_comp.half_extents * 2.0

func _on_pop_end() -> void:
	var board := (get_parent() as Entity).context as Board
	var zombie := get_parent() as BalloonZombie
	if zombie.animation_state != BalloonZombie.AnimationState.Pop:
		return
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	if board.is_in_water(position_comp.position_3d):
		(Component.require_comp(zombie, HealthComponent) as HealthComponent).current_health = 0
		zombie.queue_free()
		return
	position_comp.snap_to_ground()
	zombie.remove_tag(&"airborne")
	zombie.animation_state = BalloonZombie.AnimationState.Walk
	_update_geometry()

func _spawn_pool_splash() -> void:
	var zombie := get_parent() as Zombie
	var board := (get_parent() as Entity).context as Board
	var point := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_water_surface_z(point)
	var water_position := board.coord_3d_to_2d(point)
	var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
	splash.configure(Vector2(0.8, 0.8), zombie.z_index + 1)
	board.add_effect(splash, water_position)
	var drops := Global.entity_registry.create(&"planting_pool_particle", &"classic") as Node2D
	drops.z_as_relative = false
	drops.z_index = zombie.z_index + 1
	board.add_effect(drops, water_position)
