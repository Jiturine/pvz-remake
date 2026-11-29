class_name BattleStatistics extends RefCounted
## 订阅战场的生命耗尽事件，把真实击杀记入本局所属玩家档案。

var _board: Board
var _profile: PlayerProfile
var _dirty := false
var _watched: Dictionary[int, WeakRef] = {}

func bind_battle(board: Board, profile: PlayerProfile) -> void:
	unbind_battle()
	_board = board
	_profile = profile
	_board.entity_entered.connect(_watch_entity)
	for entity in _board.get_entities(&"zombie"):
		_watch_entity(entity)

func unbind_battle() -> void:
	flush()
	if is_instance_valid(_board) and _board.entity_entered.is_connected(_watch_entity):
		_board.entity_entered.disconnect(_watch_entity)
	for reference in _watched.values():
		var health := reference.get_ref() as HealthComponent
		if health != null:
			_unwatch_health(health)
	_watched.clear()
	_board = null
	_profile = null

## 保存战斗快照及离开关卡时落盘，不逐次击杀写文件。
func flush() -> Error:
	if not _dirty or _profile == null:
		return OK
	var error: Error = Global.game.storage.open_profile(&"vanilla", _profile.profile_id).save(_profile.save())
	if error == OK:
		_dirty = false
	else:
		push_error("击杀统计保存失败：%s" % error_string(error))
	return error

func _watch_entity(entity: Entity) -> void:
	if not entity is Zombie:
		return
	var health := Component.get_comp(entity, HealthComponent) as HealthComponent
	if health == null or _watched.has(health.get_instance_id()):
		return
	_watched[health.get_instance_id()] = weakref(health)
	health.health_depleted.connect(_on_health_depleted.bind(entity))
	health.tree_exiting.connect(_unwatch_health.bind(health), CONNECT_ONE_SHOT)

func _unwatch_health(health: HealthComponent) -> void:
	var callback := _on_health_depleted.bind(health.get_parent())
	if health.health_depleted.is_connected(callback):
		health.health_depleted.disconnect(callback)
	var exit_callback := _unwatch_health.bind(health)
	if health.tree_exiting.is_connected(exit_callback):
		health.tree_exiting.disconnect(exit_callback)
	_watched.erase(health.get_instance_id())

func _on_health_depleted(zombie: Zombie) -> void:
	if _profile == null or zombie.is_restoring or not zombie.placed or zombie.context != _board:
		return
	_dirty = true
	Global.game.player_manager.record_zombie_kill(zombie.entity_id, _profile)
