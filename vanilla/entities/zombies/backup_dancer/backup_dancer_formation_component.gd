class_name BackupDancerFormationComponent extends DancerFormationComponent
## 管理伴舞的领队关联、舞步同步及离队的功能组件

## 当前所属舞王；失去舞王后独立行动
var leader: DancingZombie

## 在舞王编组中的槽位，无领队时为 -1。
var leader_slot := -1

func _process(_delta: float) -> void:
	_update_follower()
	_update_shared_chill()

func save() -> Dictionary:
	return {
		"song_started": song_started,
		"leader_id": leader.ensure_persistent_id() if is_instance_valid(leader) else 0,
		"leader_slot": leader_slot,
	}

func restore(data: Dictionary) -> void:
	song_started = data.get("song_started", false)
	leader_slot = data["leader_slot"]
	var leader_id: int = data["leader_id"]
	# 舞王可能尚未创建，跨实体引用在第二阶段恢复。
	add_post_restore(func(context: RestoreContext) -> void:
		leader = context.find_entity(leader_id) as DancingZombie
	)

func exit_context() -> void:
	detach_from_leader()

func is_group_blocked() -> bool:
	if is_instance_valid(leader):
		var group_comp := Component.require_comp(leader, DancingZombieFormationComponent) as DancingZombieFormationComponent
		return group_comp.is_group_blocked()
	var dancer := get_parent() as BackupDancer
	return dancer.is_attacking or _movement_is_blocked(dancer)

func is_group_chilled() -> bool:
	if not is_instance_valid(leader) or leader.faction != (get_parent() as BackupDancer).faction:
		return false
	var group_comp := Component.require_comp(leader, DancingZombieFormationComponent) as DancingZombieFormationComponent
	return group_comp.is_group_chilled()

## 将伴舞关联到当前舞王及其槽位。
func assign_leader(value: DancingZombie, slot: int) -> void:
	song_started = (Component.require_comp(value, DancingZombieFormationComponent) as DancingZombieFormationComponent).song_started
	leader = value
	leader_slot = slot

## 解除领队及槽位关联，同时移除共享减速。
func detach_from_leader() -> void:
	(get_parent() as Zombie).remove_animation_timescale_modifier(&"dancer_group_chill")
	if is_instance_valid(leader):
		var group_comp := Component.get_comp(leader, DancingZombieFormationComponent) as DancingZombieFormationComponent
		if group_comp:
			group_comp.clear_follower(leader_slot, get_parent() as BackupDancer)
	leader = null
	leader_slot = -1

func _update_follower() -> void:
	var dancer := get_parent() as BackupDancer
	if not GameplayQuery.is_alive(dancer) or dancer.is_mowed:
		return
	if is_instance_valid(leader) and (not GameplayQuery.is_alive(leader) or leader.faction != dancer.faction):
		detach_from_leader()
	if not is_instance_valid(leader):
		var board := dancer.context as Board
		if board:
			var battle := Global.game.get_battle_for(board)
			var dance_time := fmod(battle.elapsed_time,
				DancingZombieFormationComponent.DANCE_STEP_TIME * DancingZombieFormationComponent.DANCE_STEP_COUNT)
			dancer.set_dance_frame(int(dance_time / DancingZombieFormationComponent.DANCE_STEP_TIME))
		return
	var group_comp := Component.require_comp(leader, DancingZombieFormationComponent) as DancingZombieFormationComponent
	dancer.set_dance_frame(group_comp.dance_frame)

func _on_death_started() -> void:
	detach_from_leader()
