class_name BobsledTeamComponent extends Component
## 雪橇上的小队控制器；独立推进载具，不以某名队员的存活或处理顺序为前提。

enum Phase {
	Pushing,
	Riding,
	Crashing
}

var speed := 0.6 * 100.0 / 80.0

## 推行雪橇的时间，结束后上车
var push_duration := 5.0

var crash_duration := 1.5

## 雪橇耐久
var off_ice_damage_per_second := 6.0 * 100.0

var phase := Phase.Pushing
var push_time_left := 5.0
var crash_time_left := -1.0
var crash_origin := Vector2.ZERO
var position_3d: Vector3:
	get:
		return (Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).position_3d
	set(value):
		(Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).position_3d = value

## 四个固定座位；保持原版成员顺序，整队解散后清空。
var members: Array[BobsledZombie] = []

## 组队时由队长 Marker 校准的地面偏移；不随手部动画重新计算。
var _sled_offset_3d := Vector3.ZERO

var _edge_damage_progress := 0.0

func _ready() -> void:
	(Component.require_comp(get_parent(), BobsledHealthComponent) as BobsledHealthComponent).health_changed.connect(_update_damage_visual)

func _process(delta: float) -> void:
	if not enabled or members.is_empty():
		return
	if phase == Phase.Crashing:
		crash_time_left = maxf(crash_time_left - delta, 0.0)
		_update_crash_visual()
		if crash_time_left <= 0.0:
			_detach_members()
			get_parent().queue_free()
		return
	var leader_position_comp := Component.require_comp(members[0], Position3DComponent) as Position3DComponent
	leader_position_comp.position_3d.x += members[0].direction * speed * delta
	leader_position_comp.snap_to_ground()
	if phase == Phase.Pushing:
		push_time_left = maxf(push_time_left - delta, 0.0)
		if push_time_left <= 0.0:
			phase = Phase.Riding
			for member in members:
				if is_instance_valid(member):
					member.animation_state = BobsledZombie.AnimationState.Jump
	_sync_positions()
	_update_edge_damage(delta)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	speed = data.get("speed", speed)
	push_duration = data.get("push_duration", push_duration)
	crash_duration = data.get("crash_duration", crash_duration)
	off_ice_damage_per_second = data.get("off_ice_damage_per_second", off_ice_damage_per_second)
	push_time_left = push_duration

func save() -> Dictionary:
	var data := super.save()
	data["speed"] = speed
	data["push_duration"] = push_duration
	data["crash_duration"] = crash_duration
	data["off_ice_damage_per_second"] = off_ice_damage_per_second
	data["phase"] = phase
	data["push_time_left"] = push_time_left
	data["crash_time_left"] = crash_time_left
	data["crash_origin"] = crash_origin
	data["sled_offset_3d"] = _sled_offset_3d
	data["edge_damage_progress"] = _edge_damage_progress
	var member_ids: Array[int] = []
	for member in members:
		member_ids.append(member.ensure_persistent_id() if is_instance_valid(member) else 0)
	data["member_ids"] = member_ids
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	speed = data["speed"]
	push_duration = data["push_duration"]
	crash_duration = data["crash_duration"]
	off_ice_damage_per_second = data["off_ice_damage_per_second"]
	phase = data["phase"]
	push_time_left = data["push_time_left"]
	crash_time_left = data["crash_time_left"]
	crash_origin = data["crash_origin"]
	_sled_offset_3d = data["sled_offset_3d"]
	_edge_damage_progress = data["edge_damage_progress"]
	# 成员可能比雪橇更晚恢复；全部实体建立后按固定座位关联，不创建新队员。
	add_post_restore(func(context: RestoreContext) -> void:
		members.clear()
		for member_id in data["member_ids"]:
			var member := context.find_entity(member_id) as BobsledZombie
			members.append(member)
			if member:
				(Component.require_comp(member, BobsledZombieMovementComponent) as BobsledZombieMovementComponent).sled = get_parent() as Bobsled
		_sync_member_geometry()
		_update_damage_visual()
		if phase == Phase.Crashing:
			_update_crash_visual()
	)

func exit_context() -> void:
	_detach_members()

## 新队员入场时组建一次小队；先赋雪橇引用，再让后续成员进入棋盘，避免递归组队。
func form_team(first_member: BobsledZombie) -> void:
	var board := (get_parent() as Entity).context as Board
	var leader_position_comp := Component.require_comp(first_member, Position3DComponent) as Position3DComponent
	position_3d = leader_position_comp.position_3d
	(get_parent() as Bobsled).direction = first_member.direction
	(get_parent() as Bobsled).faction = first_member.faction
	(get_parent() as Bobsled).place()

	_sled_offset_3d = _ground_offset_from_screen(first_member.bobsled_marker.global_position - first_member.global_position)
	# 先由 Marker 反算队长，之后的移动再从队长正向确定雪橇位置。
	leader_position_comp.position_3d = position_3d - _sled_offset_3d
	leader_position_comp.snap_to_ground()
	members.append(first_member)
	(Component.require_comp(first_member, BobsledZombieMovementComponent) as BobsledZombieMovementComponent).sled = get_parent() as Bobsled
	for _index in 3:
		var member := Global.entity_registry.create(&"bobsled_zombie", &"classic") as BobsledZombie
		member.faction = first_member.faction
		member.direction = first_member.direction
		(Component.require_comp(member, BobsledZombieMovementComponent) as BobsledZombieMovementComponent).sled = get_parent() as Bobsled
		(Component.require_comp(member, Position3DComponent) as Position3DComponent).position_3d = position_3d
		members.append(member)
		board.add_entity(member)
		member.place()
	_sync_positions()
	_sync_member_geometry()

## 编组期间成员被直接移除时，按原版结束整支小队。
func remove_member(_member: BobsledZombie) -> void:
	# 仍在编组中的成员被直接移除时，整队一同结束
	destroy_team()

## 烧毁只生成一份灰烬；成员自身的伤害不参与载具承伤计算。
func destroy_team(burn: bool = false) -> void:
	var remaining: Array[BobsledZombie] = members.duplicate()
	members.clear()
	for index in remaining.size():
		var member := remaining[index]
		if not is_instance_valid(member):
			continue
		(Component.require_comp(member, BobsledZombieMovementComponent) as BobsledZombieMovementComponent).sled = null
		var health_comp := Component.require_comp(member, BobsledZombieHealthComponent) as BobsledZombieHealthComponent
		if health_comp.current_health <= 0:
			member.queue_free()
		elif burn and index == 0:
			health_comp.take_damage(health_comp.current_health, {"damage_type": &"ash"})
		else:
			health_comp.kill({"corpse_mode": &"remove"})
	get_parent().queue_free()

## 雪橇耐久耗尽，开始下车；对外作为载具生命组件的接口。
func start_crash() -> void:
	if phase == Phase.Crashing:
		return
	_start_crash()

func _update_edge_damage(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var road := board.get_ice_road(board.get_nearest_row(position_3d))
	if road != null and road.time_left > 0.0:
		if not road.melting:
			road.time_left = maxf(road.time_left, 5.0)
		# 原版只在越过冰道左端后损坏，右侧场外入场不会扣耐久。
		if position_3d.x + 10.0 / 80.0 >= road.min_x:
			return
	_edge_damage_progress += off_ice_damage_per_second * delta
	var damage := int(_edge_damage_progress + 1e-9)
	if damage <= 0:
		return
	_edge_damage_progress = maxf(_edge_damage_progress - damage, 0.0)
	(Component.require_comp(get_parent(), BobsledHealthComponent) as BobsledHealthComponent).take_damage(damage)

func _update_damage_visual() -> void:
	var health_comp := Component.require_comp(get_parent(), BobsledHealthComponent) as BobsledHealthComponent
	var stage := 0
	if phase == Phase.Crashing:
		stage = 3
	elif health_comp.current_health < health_comp.max_health / 3:
		stage = 2
	elif health_comp.current_health < health_comp.max_health * 2 / 3:
		stage = 1
	(get_parent() as Bobsled).set_damage_stage(stage)

func _start_crash() -> void:
	phase = Phase.Crashing
	crash_time_left = crash_duration
	crash_origin = (get_parent() as Bobsled).global_position
	(Component.require_comp(get_parent(), BoxGeometryComponent) as BoxGeometryComponent).set_blocked(&"crashed", true)
	_sync_member_geometry()
	var board := (get_parent() as Entity).context as Board
	var row_y := board.coord_grid_to_3d(0, board.get_nearest_row(position_3d)).y
	for member in members:
		if not is_instance_valid(member):
			continue
		var position_comp := Component.require_comp(member, Position3DComponent) as Position3DComponent
		position_comp.set_blocked(&"bobsled", false)
		# 推车两侧的站位只用于编组；下车统一回到雪橇所属道路，避免站位偏移跨行。
		position_comp.position_3d.y = row_y
		position_comp.snap_to_ground()
		position_comp.calc_position_2d()
		member.start_walk()

func _sync_positions() -> void:
	var board := (get_parent() as Entity).context as Board
	var sled := get_parent() as Bobsled
	var leader_position_comp := Component.require_comp(members[0], Position3DComponent) as Position3DComponent
	var origin := leader_position_comp.position_3d
	origin.z = board.get_ground_z(origin)
	position_3d = origin + _sled_offset_3d
	position_3d.z = board.get_ground_z(position_3d)
	sled.global_position = board.coord_3d_to_2d(position_3d)
	sled.z_index = Position3DComponent.calculate_render_z_index(position_3d)
	var row_offsets := [0.0, -19.0, -3.0, -19.0]
	for index in members.size():
		var member := members[index]
		if not is_instance_valid(member):
			continue
		var position_comp := Component.require_comp(member, Position3DComponent) as Position3DComponent
		var row_offset := _ground_offset_from_screen(Vector2(0.0, row_offsets[index])).y
		var in_front := phase == Phase.Pushing
		if phase == Phase.Riding:
			var playback := member.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
			var progress := clampf(playback.get_current_play_position() / maxf(playback.get_current_length(), 0.001), 0.0, 1.0)
			row_offset = lerpf(row_offset, 0.0, progress)
			in_front = progress < 0.5
		position_comp.position_3d = origin + Vector3(index * 50.0 / 80.0, row_offset, 0.0)
		position_comp.snap_to_ground()
		position_comp.calc_position_2d()
		# 站位深度不替代车壳遮挡关系：推车与起跳前半段，偶数位仍在外壳前。
		member.z_index = sled.z_index + (2 if in_front and index % 2 == 0 else 0)

## 按当前棋盘的平面投影比例，把场景像素偏移换成地面 x/y 偏移
func _ground_offset_from_screen(offset: Vector2) -> Vector3:
	var board := (get_parent() as Entity).context as Board
	var origin := board.coord_3d_to_2d(Vector3.ZERO)
	var projection := Transform2D(
		board.coord_3d_to_2d(Vector3.RIGHT) - origin,
		board.coord_3d_to_2d(Vector3(0.0, 1.0, 0.0)) - origin,
		Vector2.ZERO,
	)
	var ground := projection.affine_inverse() * offset
	return Vector3(ground.x, ground.y, 0.0)

func _update_crash_visual() -> void:
	var progress := clampf(1.0 - crash_time_left / crash_duration, 0.0, 1.0)
	var sled := get_parent() as Bobsled
	sled.global_position = crash_origin + Vector2(-50.0 * sin(progress * PI * 0.5), 5.0 * minf(progress * 2.0, 1.0))
	sled.modulate.a = clampf(crash_time_left / 0.3, 0.0, 1.0)

func _detach_members() -> void:
	for member in members:
		if not is_instance_valid(member):
			continue
		var movement_comp := Component.require_comp(member, BobsledZombieMovementComponent) as BobsledZombieMovementComponent
		movement_comp.sled = null
		member.remove_tag(&"off_ground")
		member.remove_tag(&"untargetable")
		(Component.require_comp(member, BoxGeometryComponent) as BoxGeometryComponent).set_blocked(&"bobsled", false)
		if GameplayQuery.is_alive(member):
			member.start_walk()
	members.clear()

## 编组时只使用载具大框；损坏过渡只开放首位的小框，并保留原版离地伤害筛选。
func _sync_member_geometry() -> void:
	(Component.require_comp(get_parent(), BoxGeometryComponent) as BoxGeometryComponent).set_blocked(&"crashed", phase == Phase.Crashing)
	for index in members.size():
		var member := members[index]
		if not is_instance_valid(member):
			continue
		var crashing := phase == Phase.Crashing
		(Component.require_comp(member, BoxGeometryComponent) as BoxGeometryComponent).set_blocked(&"bobsled", not crashing or index != 0)
		if not crashing or index != 0:
			member.add_tag(&"untargetable")
		else:
			member.remove_tag(&"untargetable")
		if crashing:
			member.add_tag(&"off_ground")
