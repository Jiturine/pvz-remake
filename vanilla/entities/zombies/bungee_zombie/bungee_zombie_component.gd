class_name BungeeZombieComponent extends Component
## 管理落点预定、下降等待、动画抓取、携带升起和僵尸空投。

enum Phase {
	Drop,
	Wait,
	Grab,
	Raise
}

const TARGET_ENTRY_HEIGHT := 3000.0 / 80.0
const TARGET_ENTRY_DISTANCE := 400.0 / 80.0
const TARGET_LANDING_HEIGHT := 2596.0 / 80.0
const SCREAM_HEIGHT := 1500.0 / 80.0

## 高度与速度均采用 3D 格单位；每格高度对应 80px。
var start_height := 3000.0 / 80.0
var start_height_variation := 150.0 / 80.0
var drop_speed := 800.0 / 80.0
var raise_speed := 800.0 / 80.0

## 升起至此高度后离场（格）。
var exit_height := 600.0 / 80.0

## 下降到此高度后检查保护伞（格）。
var umbrella_height := 40.0 / 80.0

## 落地后开始抓取前的等待时间（秒）。
var wait_duration := 3.0

var phase := Phase.Drop
var altitude := 3000.0 / 80.0
var wait_left := 3.0
var target_coord := Vector2i(-1, -1)
var target_plant: Plant
var cord: BungeeCord
var target_visual: BungeeTarget

# 被运送僵尸仍是独立战场实体，按实例 ID 保存引用。
var _delivered_zombie: Zombie
var _is_delivery := false
# 僵王召唤指定的素材原点屏幕线；普通出怪不指定。
var _start_screen_y := NAN
var _grabbed_plant: Plant
var _screamed := false
var _delivery_was_untargetable := false
var _delivery_shadow_was_visible := true

func _ready() -> void:
	(get_parent() as BungeeZombie).animation_grab_end.connect(_on_grab_end)

func _process(delta: float) -> void:
	var zombie := get_parent() as BungeeZombie
	if not enabled or target_coord.x < 0 or not GameplayQuery.is_alive(zombie):
		return
	# 定身暂停阶段计时；单纯寒冷只影响动画，不重复缩放此处的速度。
	if is_zero_approx(zombie.get_effective_animation_timescale()):
		return
	match phase:
		Phase.Drop:
			var previous_altitude := altitude
			altitude = maxf(altitude - drop_speed * delta, 0.0)
			if previous_altitude > TARGET_LANDING_HEIGHT and altitude <= TARGET_LANDING_HEIGHT and not _is_delivery:
				Global.audio_manager.play_sfx(&"grassstep")
			if not _screamed and altitude < SCREAM_HEIGHT:
				_screamed = true
				if is_nan(_start_screen_y):
					Global.audio_manager.play_sfx(&"bungee_scream")
			if altitude <= umbrella_height and _reflect_by_umbrella():
				_start_raising()
			elif altitude <= 0.0:
				if _is_delivery:
					_release_delivery()
					_start_raising()
				else:
					phase = Phase.Wait
					_update_targetability()
					wait_left = wait_duration
					zombie.start_waiting()
		Phase.Wait:
			wait_left -= delta
			if wait_left <= 0.0:
				phase = Phase.Grab
				_grabbed_plant = find_steal_target(zombie.context as Board, target_coord)
				zombie.start_grab()
		Phase.Raise:
			altitude += raise_speed * delta
			if altitude >= exit_height:
				zombie.queue_free()
	_sync_position()
	_update_delivery_position()

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	start_height = data.get("start_height", start_height)
	start_height_variation = data.get("start_height_variation", start_height_variation)
	drop_speed = data.get("drop_speed", drop_speed)
	raise_speed = data.get("raise_speed", raise_speed)
	exit_height = data.get("exit_height", exit_height)
	umbrella_height = data.get("umbrella_height", umbrella_height)
	wait_duration = data.get("wait_duration", wait_duration)
	altitude = start_height + randf_range(0.0, start_height_variation)
	wait_left = wait_duration

func save() -> Dictionary:
	var carried := {}
	if is_instance_valid(target_plant) and not target_plant.is_queued_for_deletion():
		carried = {"entity_id": target_plant.entity_id, "data": target_plant.save()}
	return {
		"start_height": start_height,
		"start_height_variation": start_height_variation,
		"drop_speed": drop_speed,
		"raise_speed": raise_speed,
		"exit_height": exit_height,
		"umbrella_height": umbrella_height,
		"wait_duration": wait_duration,
		"phase": phase,
		"altitude": altitude,
		"wait_left": wait_left,
		"target_coord": target_coord,
		"carried_plant": carried,
		"is_delivery": _is_delivery,
		"start_screen_y": _start_screen_y,
		"grabbed_id": _grabbed_plant.ensure_persistent_id() if GameplayQuery.is_alive(_grabbed_plant) else 0,
		"screamed": _screamed,
		"delivery_was_untargetable": _delivery_was_untargetable,
		"delivery_shadow_was_visible": _delivery_shadow_was_visible,
		"delivered_id": _delivered_zombie.ensure_persistent_id() if is_instance_valid(_delivered_zombie) else 0,
	}

func restore(data: Dictionary) -> void:
	start_height = data["start_height"]
	start_height_variation = data.get("start_height_variation", start_height_variation)
	drop_speed = data["drop_speed"]
	raise_speed = data["raise_speed"]
	exit_height = data["exit_height"]
	umbrella_height = data["umbrella_height"]
	wait_duration = data["wait_duration"]
	phase = data["phase"]
	altitude = data["altitude"]
	wait_left = data["wait_left"]
	target_coord = data["target_coord"]
	_is_delivery = data["is_delivery"]
	_start_screen_y = data["start_screen_y"]
	_screamed = data.get("screamed", phase != Phase.Drop or altitude < SCREAM_HEIGHT)
	_delivery_was_untargetable = data.get("delivery_was_untargetable", false)
	_delivery_shadow_was_visible = data.get("delivery_shadow_was_visible", true)
	# 携带植物属于本实体的嵌套快照，创建和节点挂接不依赖战场入树。
	var carried: Dictionary = data.get("carried_plant", {})
	if not carried.is_empty():
		target_plant = Global.entity_registry.create_without_components(StringName(carried.entity_id)) as Plant
		target_plant.restore(carried.data)
		_pause_carried_plant()
		(get_parent() as BungeeZombie).carry_container.add_child(target_plant)
	add_post_restore(func(context: RestoreContext) -> void:
		_grabbed_plant = context.find_entity(data.get("grabbed_id", 0)) as Plant
		if phase == Phase.Grab and not data.has("grabbed_id"):
			_grabbed_plant = find_steal_target(context.root as Board, target_coord)
		if is_instance_valid(target_plant):
			var related: Array[Entity] = context.entities.duplicate()
			related.append(target_plant)
			# 携带中的植物仅借助战场完成恢复，随后退出玩法上下文。
			target_plant.enter_context(context.root)
			target_plant.run_post_restore(RestoreContext.new(context.root as Board, related))
			target_plant.exit_context()
			_pause_carried_plant()
		# 只有跨实体引用必须等待关卡完成全部实体的创建。
		_delivered_zombie = context.find_entity(data["delivered_id"]) as Zombie
		_set_delivery_blocked(true)
		if target_coord.x >= 0:
			_create_visuals()
			_sync_position()
			_update_delivery_position()
		_update_targetability()
	)

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	var battle := Global.game.get_battle_for(board)
	if battle != null and not battle.planting.replacement_blockers.has(_blocks_grabbed_replacement):
		battle.planting.replacement_blockers.append(_blocks_grabbed_replacement)
	var zombie := get_parent() as BungeeZombie
	_update_targetability()
	if zombie.is_restoring:
		return
	if _is_delivery:
		zombie.start_raise()
		var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		position_comp.position_3d = board.coord_grid_to_3d(target_coord.x, target_coord.y)
		_create_visuals()
		_sync_position()
		_update_delivery_position()
	else:
		_begin_drop()

func exit_context() -> void:
	var board := (get_parent() as Entity).context as Board
	var battle := Global.game.get_battle_for(board)
	if battle != null:
		battle.planting.replacement_blockers.erase(_blocks_grabbed_replacement)
	# 运送途中中断时，尚未落地的关联僵尸与携带者一起离场。
	if is_instance_valid(_delivered_zombie):
		_delivered_zombie.queue_free()
		_delivered_zombie = null
	# 抓取完成前植物仍在原格；提起后随携带者一起移除。
	if is_instance_valid(target_plant):
		target_plant.queue_free()
		target_plant = null
	_remove_target_visual()
	_grabbed_plant = null


## 抓取动画期间不能用包扎术替换被抓植株；规则随蹦极入场和离场登记。
func _blocks_grabbed_replacement(target: Plant) -> bool:
	return not _is_delivery and phase == Phase.Grab and target == _grabbed_plant \
		and GameplayQuery.is_alive(target)

## 指定素材原点的起始屏幕线，用于特殊入场。
func configure_entry(start_screen_y: float) -> void:
	_start_screen_y = start_screen_y

## 空投在入场前指定关联僵尸和格子，不随机寻找植物。
func configure_delivery(zombie: Zombie, coord: Vector2i) -> void:
	_is_delivery = true
	_delivered_zombie = zombie
	_delivery_was_untargetable = zombie.has_tag(&"untargetable")
	_delivery_shadow_was_visible = zombie.shadow != null and zombie.shadow.visible
	target_coord = coord
	_set_delivery_blocked(true)

func _begin_drop() -> void:
	var zombie := get_parent() as BungeeZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_queued_for_deletion():
		return
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var ground_position := position_comp.position_3d
	ground_position.z = board.get_ground_z(ground_position)
	target_coord = board.coord_2d_to_grid(board.coord_3d_to_2d(ground_position))
	if not is_nan(_start_screen_y):
		# 由素材原点与指定屏幕线的高度差换算起始高度。
		altitude = maxf((board.coord_3d_to_2d(position_comp.position_3d).y + zombie.body_correct.position.y - _start_screen_y) / 80.0, 0.0)
	zombie.start_drop()
	_create_visuals()
	_sync_position()

func _create_visuals() -> void:
	var zombie := get_parent() as BungeeZombie
	if not is_instance_valid(cord):
		cord = zombie.cord_scene.instantiate() as BungeeCord
		zombie.cord_attach_marker.add_child(cord)
	if _is_delivery or not is_nan(_start_screen_y) or phase == Phase.Raise or is_instance_valid(target_visual):
		return
	target_visual = zombie.target_scene.instantiate() as BungeeTarget
	var board := (get_parent() as Entity).context as Board
	var point := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_ground_z(point)
	target_visual.z_index = Position3DComponent.calculate_render_z_index(point)
	board.add_effect(target_visual, board.coord_3d_to_2d(point))
	_sync_target_visual()

func _remove_target_visual() -> void:
	if is_instance_valid(target_visual):
		target_visual.queue_free()
	target_visual = null

func _sync_position() -> void:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	position_comp.shadow = (get_parent() as BungeeZombie).shadow
	position_comp.shadow_surface_z = board.get_ground_z(position_comp.position_3d)
	position_comp.position_3d.z = position_comp.shadow_surface_z + altitude
	position_comp.calc_position_2d()
	(get_parent() as BungeeZombie).sync_carried_visual()
	if is_instance_valid(cord):
		cord.extend_to_viewport_top()
	_sync_target_visual()
	(get_parent() as BungeeZombie).set_drop_shadow(altitude)

func _sync_target_visual() -> void:
	if is_instance_valid(target_visual):
		target_visual.set_drop_progress((TARGET_ENTRY_HEIGHT - altitude) / TARGET_ENTRY_DISTANCE if phase == Phase.Drop else 1.0)

func _update_targetability() -> void:
	var zombie := get_parent() as BungeeZombie
	var geometry_comp := Component.require_comp(zombie, GeometryComponent) as GeometryComponent
	geometry_comp.set_blocked(&"bungee_airborne", phase not in [Phase.Wait, Phase.Grab])
	if phase in [Phase.Wait, Phase.Grab]:
		zombie.remove_tag(&"untargetable")
	else:
		zombie.add_tag(&"untargetable")

func _start_raising() -> void:
	phase = Phase.Raise
	_update_targetability()
	(get_parent() as BungeeZombie).start_raise()
	_remove_target_visual()

func _reflect_by_umbrella() -> bool:
	var board := (get_parent() as Entity).context as Board
	for entity in board.get_entities(&"plant"):
		var guard_comp := Component.get_comp(entity, UmbrellaLeafComponent) as UmbrellaLeafComponent
		if guard_comp and guard_comp.protects_grid(target_coord):
			Global.audio_manager.play_sfx(&"boing")
			Global.audio_manager.play_sfx(&"umbrella")
			guard_comp.reflect_airborne_threat()
			return true
	return false

## 抓取结束由动画信号驱动，不再用时长补偿。
func _on_grab_end() -> void:
	var zombie := get_parent() as BungeeZombie
	if not enabled or phase != Phase.Grab or not GameplayQuery.is_alive(zombie) \
			or zombie.get_current_animation_info().delta <= 0.0:
		return
	var board := (get_parent() as Entity).context as Board
	# 只提起抓取开始时锁定的植株，不能改抓此后补种的替代物。
	if GameplayQuery.is_alive(_grabbed_plant) and _grabbed_plant in board.get_plants_at(target_coord):
		target_plant = _grabbed_plant
	_grabbed_plant = null
	if target_plant:
		Global.audio_manager.play_sfx(&"floop")
		board.remove_plant_entity(target_plant)
		target_plant.exit_context()
		target_plant.reparent(zombie.carry_container, false)
		_pause_carried_plant()
	_start_raising()

## 携带物不再参与战场玩法，整棵节点树和动画一起暂停。
func _pause_carried_plant() -> void:
	target_plant.process_mode = Node.PROCESS_MODE_DISABLED
	target_plant.animation_tree.active = false
	target_plant.animation_player.active = false
	(Component.require_comp(target_plant, Position3DComponent) as Position3DComponent).sync_visual_position = false
	target_plant.position = Vector2.ZERO
	target_plant.z_index = 0
	if target_plant.shadow:
		target_plant.shadow.hide()

## 偷取依次选择主体、南瓜壳、底座，并排除不可搬运的植物。
static func find_steal_target(board: Board, coord: Vector2i) -> Plant:
	for slot in [&"main", &"shell", &"bottom"]:
		var plant := board.get_plant(coord, slot)
		if plant and GameplayQuery.is_alive(plant):
			if plant.entity_id in [&"grave_buster", &"cob_cannon"]:
				return null
			return plant
	return null

func _set_delivery_blocked(blocked: bool) -> void:
	if not is_instance_valid(_delivered_zombie):
		return
	for child in _delivered_zombie.get_children():
		if child is MovementComponent or child is AttackComponent or child is GeometryComponent or child is StatusComponent:
			(child as Component).set_blocked(&"bungee_delivery", blocked)
	if blocked:
		_delivered_zombie.add_tag(&"untargetable")
	elif not _delivery_was_untargetable:
		_delivered_zombie.remove_tag(&"untargetable")
	if _delivered_zombie.shadow:
		_delivered_zombie.shadow.visible = not blocked and _delivery_shadow_was_visible
	_set_delivery_pose(blocked)

## 空投姿态由运送组件选择，被运送本体不需要了解蹦极规则。
func _set_delivery_pose(carried: bool) -> void:
	var zombie := _delivered_zombie
	if not (zombie is NormalZombieBase or zombie is LadderZombie):
		return
	zombie.is_idle = carried
	if not carried:
		zombie.remove_animation_timescale_modifier(&"bungee_delivery")
	if not GameplayQuery.is_alive(zombie):
		return
	if zombie is NormalZombieBase:
		zombie.animation_state = NormalZombieBase.AnimationState.Idle if carried else NormalZombieBase.AnimationState.Walk
	elif carried:
		zombie.animation_state = LadderZombie.AnimationState.Idle
	else:
		(Component.require_comp(zombie, LadderZombieComponent) as LadderZombieComponent).resume_movement_animation()
	if carried:
		var playback := zombie.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
		playback.start(&"Idle", true)
		zombie.set_animation_timescale_modifier(&"bungee_delivery", 0.0)

func _release_delivery() -> void:
	if is_instance_valid(_delivered_zombie):
		var position_comp := Component.require_comp(_delivered_zombie, Position3DComponent) as Position3DComponent
		position_comp.snap_to_ground()
		_set_delivery_blocked(false)
		position_comp.calc_position_2d()
	_delivered_zombie = null

func _update_delivery_position() -> void:
	var board := (get_parent() as Entity).context as Board
	if not is_instance_valid(_delivered_zombie) or not GameplayQuery.is_alive(_delivered_zombie):
		return
	var carrier := get_parent() as BungeeZombie
	var position_comp := Component.require_comp(carrier, Position3DComponent) as Position3DComponent
	var carried_comp := Component.require_comp(_delivered_zombie, Position3DComponent) as Position3DComponent
	var offset := carrier.carry_marker.global_position - carrier.global_position
	carried_comp.position_3d = position_comp.position_3d + Vector3(offset.x / 80.0, 0.0, -offset.y / 80.0)
	carried_comp.shadow_surface_z = board.get_ground_z(carried_comp.position_3d)
	carried_comp.calc_position_2d()
	# 通用放置会显示阴影，空投期间由携带者在同步位置后保持隐藏。
	if _delivered_zombie.shadow:
		_delivered_zombie.shadow.hide()
