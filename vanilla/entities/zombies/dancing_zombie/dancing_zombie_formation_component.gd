class_name DancingZombieFormationComponent extends DancerFormationComponent
## 管理舞王的召唤阶段、四个伴舞槽位及共享舞步的组件

enum Phase {
	DancingIn,
	Pointing,
	PointHold,
	Dancing
}

const DANCE_STEP_TIME := 0.2

const DANCE_STEP_COUNT := 23

## 召唤槽位相对舞王的格偏移
const SLOT_OFFSETS: Array[Vector2] = [
	Vector2(0.0, -1.0),
	Vector2(0.0, 1.0),
	Vector2(-1.25, 0.0),
	Vector2(1.25, 0.0),
]

## 月球漫步入场持续时间的随机范围（秒）。
var intro_time_range := Vector2(3.0, 3.11)
## 指向召唤动画结束后的停留时间（秒）。
var point_hold_time := 2.0
## 伴舞缺位后，等待下一个补召舞步前的延迟（秒）。
var resummon_delay := 1.0

## 当前召唤阶段。
var phase := Phase.DancingIn
## 当前共享舞步帧，由战场舞步时钟推进。
var dance_frame := 0
## 上、下、左、右四个编组槽位，空槽位等待舞王补召。
var followers: Array[BackupDancer] = [null, null, null, null]

var _phase_time_left := 0.0
var _resummon_time_left := -1.0
var _formation_faction: Character.Faction

func _ready() -> void:
	super._ready()
	var dancing := get_parent() as DancingZombie
	_formation_faction = dancing.faction
	dancing.point_animation_finished.connect(_on_point_animation_finished)
	dancing.attack_requested.connect(_on_attack_requested)
	dancing.walk_requested.connect(_on_walk_requested)
	if not dancing.is_restoring:
		phase = Phase.DancingIn
		_phase_time_left = randf_range(intro_time_range.x, intro_time_range.y)
		dancing.show_moonwalk()
		dancing.set_dance_mirrored(true)
		dancing.set_spotlight_visible(false)

func _process(delta: float) -> void:
	_update_leader(delta, get_parent() as DancingZombie)
	_update_shared_chill()

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	intro_time_range = data.get("intro_time_range", intro_time_range)
	point_hold_time = data.get("point_hold_time", point_hold_time)
	resummon_delay = data.get("resummon_delay", resummon_delay)

func save() -> Dictionary:
	var ids: Array[int] = []
	for follower in followers:
		ids.append(follower.ensure_persistent_id() if is_instance_valid(follower) else 0)
	return {
		"song_started": song_started,
		"intro_time_range": intro_time_range,
		"point_hold_time": point_hold_time,
		"resummon_delay": resummon_delay,
		"phase": phase,
		"dance_frame": dance_frame,
		"phase_time_left": _phase_time_left,
		"resummon_time_left": _resummon_time_left,
		"follower_ids": ids,
	}

func restore(data: Dictionary) -> void:
	song_started = data.get("song_started", false)
	intro_time_range = data["intro_time_range"]
	point_hold_time = data["point_hold_time"]
	resummon_delay = data["resummon_delay"]
	phase = data["phase"]
	dance_frame = data["dance_frame"]
	_phase_time_left = data["phase_time_left"]
	_resummon_time_left = data["resummon_time_left"]
	var ids: Array[int] = []
	ids.assign(data["follower_ids"])
	# 伴舞可能尚未创建，待全部实体恢复后按持久 ID 重建槽位引用。
	add_post_restore(func(context: RestoreContext) -> void:
		for slot in followers.size():
			followers[slot] = context.find_entity(ids[slot]) as BackupDancer
	)

func exit_context() -> void:
	_detach_followers()

## 指向和停留阶段禁止舞王开始啃咬。
func can_attack_target(_target: Character) -> bool:
	return phase not in [Phase.Pointing, Phase.PointHold]

func is_group_blocked() -> bool:
	var dancing := get_parent() as DancingZombie
	if dancing.is_attacking or _movement_is_blocked(dancing):
		return true
	for follower in followers:
		if is_instance_valid(follower) and (follower.is_attacking or _movement_is_blocked(follower)):
			return true
	return false

func is_group_chilled() -> bool:
	var dancing := get_parent() as DancingZombie
	if _has_chill(dancing):
		return true
	for follower in followers:
		if is_instance_valid(follower) and follower.faction == dancing.faction and _has_chill(follower):
			return true
	return false

## 清除指定槽位中已经离队的伴舞。
func clear_follower(slot: int, dancer: BackupDancer) -> void:
	if slot >= 0 and slot < followers.size() and followers[slot] == dancer:
		followers[slot] = null

func _update_leader(delta: float, dancing: DancingZombie) -> void:
	var board := (get_parent() as Entity).context as Board
	if dancing.faction != _formation_faction:
		_detach_followers()
		_formation_faction = dancing.faction
	if not GameplayQuery.is_alive(dancing) or dancing.is_mowed:
		return
	var position_comp := _position(dancing)
	if board:
		var dance_time := fmod(Global.game.get_battle_for(board).elapsed_time, DANCE_STEP_TIME * DANCE_STEP_COUNT)
		dance_frame = int(dance_time / DANCE_STEP_TIME) % DANCE_STEP_COUNT
	match phase:
		Phase.DancingIn:
			if board and position_comp.position_3d.x > board.get_grid_right_boundary():
				return
			_phase_time_left = maxf(_phase_time_left - delta, 0.0)
			if _phase_time_left <= 0.0:
				_begin_pointing(false)
		Phase.PointHold:
			_phase_time_left = maxf(_phase_time_left - delta, 0.0)
			if _phase_time_left <= 0.0:
				phase = Phase.Dancing
				_show_dance_step(dancing)
		Phase.Dancing:
			_update_resummon(delta, dancing)
	_update_dance_visual(dancing)

## 正常跳舞时选择舞步动画；入场及抬臂舞步可额外镜像身体。
func _update_dance_visual(dancing: DancingZombie) -> void:
	if phase == Phase.Dancing and not dancing.is_attacking:
		_show_dance_step(dancing)
	var mirrored := not dancing.is_attacking and (phase == Phase.DancingIn \
		or phase == Phase.Dancing and dance_frame in [12, 13, 14, 18, 19, 20])
	dancing.set_dance_mirrored(mirrored)

func _show_dance_step(dancing: DancingZombie) -> void:
	if dance_frame <= 11:
		dancing.show_walk()
	else:
		dancing.show_arm_raise(dance_frame == 12)

func _begin_pointing(with_light: bool) -> void:
	var dancing := get_parent() as DancingZombie
	if dancing.has_tag(&"headless"):
		phase = Phase.Dancing
		_show_dance_step(dancing)
		return
	phase = Phase.Pointing
	dancing.show_point()
	dancing.set_dance_mirrored(false)
	dancing.set_spotlight_visible(with_light)

func _update_resummon(delta: float, dancing: DancingZombie) -> void:
	if dancing.has_tag(&"headless") or not _needs_more_dancers():
		_resummon_time_left = -1.0
		return
	if _resummon_time_left < 0.0:
		_resummon_time_left = resummon_delay
	_resummon_time_left = maxf(_resummon_time_left - delta, 0.0)
	if _resummon_time_left <= 0.0 and dance_frame == 12:
		_resummon_time_left = -1.0
		_begin_pointing(true)

func _summon_missing_dancers() -> void:
	var board := (get_parent() as Entity).context as Board
	var dancing := get_parent() as DancingZombie
	var position_comp := _position(dancing)
	if board == null:
		return
	var statuses_comp := Component.require_comp(dancing, StatusComponent) as StatusComponent
	var mind_controlled := statuses_comp.has_status(&"vanilla:mind_controlled")
	var current_row := board.get_nearest_row(position_comp.position_3d)
	for slot in followers.size():
		if is_instance_valid(followers[slot]):
			continue
		var offset := SLOT_OFFSETS[slot]
		var row := current_row + int(offset.y)
		if row < 0 or row >= board.get_grid_rows() or board.is_water_row(row):
			continue
		var dancer := Global.entity_registry.create(&"backup_dancer", &"classic") as BackupDancer
		if dancer == null:
			continue
		dancer.faction = Character.Faction.Plant if mind_controlled else dancing.faction
		dancer.direction = dancing.direction
		var dancer_group_comp := Component.require_comp(dancer, BackupDancerFormationComponent) as BackupDancerFormationComponent
		dancer_group_comp.assign_leader(dancing, slot)
		var dancer_position_comp := _position(dancer)
		dancer_position_comp.position_3d = position_comp.position_3d
		dancer_position_comp.position_3d.y = board.coord_grid_to_3d(0, row).y
		dancer_position_comp.position_3d.x += offset.x
		dancer_position_comp.position_3d.z = board.get_ground_z(dancer_position_comp.position_3d)
		dancer_position_comp.calc_position_2d()
		var surface_position := board.coord_3d_to_2d(dancer_position_comp.position_3d)
		followers[slot] = dancer
		board.add_entity(dancer)
		dancer.place()
		if mind_controlled:
			var application := {"source": dancing}
			(Component.require_comp(dancer, StatusComponent) as StatusComponent).apply_status(&"vanilla:mind_controlled", application)
		var rise := Global.entity_registry.create(&"dancer_rise") as DancerRise
		rise.z_index = dancer.z_index
		board.add_effect(rise, surface_position)

func _needs_more_dancers() -> bool:
	var board := (get_parent() as Entity).context as Board
	var position_comp := _position(get_parent() as DancingZombie)
	if board == null:
		return false
	var row := board.get_nearest_row(position_comp.position_3d)
	for slot in followers.size():
		var slot_row := row + int(SLOT_OFFSETS[slot].y)
		if slot_row < 0 or slot_row >= board.get_grid_rows() or board.is_water_row(slot_row):
			continue
		if not is_instance_valid(followers[slot]):
			return true
	return false

func _detach_followers() -> void:
	(get_parent() as Zombie).remove_animation_timescale_modifier(&"dancer_group_chill")
	for slot in followers.size():
		var follower := followers[slot]
		if not is_instance_valid(follower):
			continue
		var group_comp := Component.get_comp(follower, BackupDancerFormationComponent) as BackupDancerFormationComponent
		if group_comp:
			group_comp.detach_from_leader()
		follower.remove_animation_timescale_modifier(&"dancer_group_chill")
		followers[slot] = null

func _on_point_animation_finished() -> void:
	var dancing := get_parent() as DancingZombie
	if phase != Phase.Pointing or not GameplayQuery.is_alive(dancing) or dancing.is_mowed:
		return
	if (dancing.context as Board).get_entities(&"zombie").size() <= 15:
		for zombie in (dancing.context as Board).get_entities(&"zombie"):
			var formation := Component.get_comp(zombie, DancerFormationComponent) as DancerFormationComponent
			if formation:
				formation.song_started = true
		Global.audio_manager.replay_bound_sfx(&"dancer")
	_summon_missing_dancers()
	phase = Phase.PointHold
	_phase_time_left = point_hold_time
	dancing.set_spotlight_visible(true)

func _on_attack_requested() -> void:
	if phase == Phase.DancingIn:
		_phase_time_left = 0.0
	else:
		var dancing := get_parent() as DancingZombie
		dancing.show_attack()
		dancing.set_dance_mirrored(false)

func _on_walk_requested() -> void:
	var dancing := get_parent() as DancingZombie
	dancing.is_attacking = false
	match phase:
		Phase.DancingIn:
			dancing.show_moonwalk()
		Phase.Pointing, Phase.PointHold:
			dancing.show_point()
		Phase.Dancing:
			_show_dance_step(dancing)
	_update_dance_visual(dancing)

func _on_death_started() -> void:
	var dancing := get_parent() as DancingZombie
	dancing.set_dance_mirrored(false)
	dancing.set_spotlight_visible(false)
	_detach_followers()
