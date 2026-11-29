class_name StatusComponent extends Component
## 管理状态实例的接收资格、计时、生命周期与存档。

var active_statuses: Dictionary[StringName, StatusInstance] = {}

## info 仅沿本次调用传递，状态自行读取和保存需要的字段。
func apply_status(status_id: StringName, info: Dictionary = {}) -> Dictionary:
	if not can_apply_status(status_id):
		return {}
	var instance := get_status(status_id)
	var is_new := instance == null
	if is_new:
		instance = Global.game.status_manager.create_status(status_id)
		if instance == null:
			push_warning("状态未注册：%s。" % status_id)
			return {}
	instance.refresh(info)
	# 先完成实例数据与集合更新，回调才能查询完整状态。
	active_statuses[status_id] = instance
	if not instance._effects_applied:
		instance._effects_applied = true
		_apply_status_effect(instance)
	else:
		_update_status_effect(instance, info)
	if active_statuses.get(status_id) == instance:
		instance.on_inflicted(self, info)
	if active_statuses.get(status_id) == instance and instance.remaining_time == 0.0:
		remove_status(status_id)
	return {"applied": true, "is_new": is_new, "instance": instance}

## 接收资格由宿主专属组件决定；读档不重新判定资格。
func can_apply_status(_status_id: StringName) -> bool:
	return true

func remove_status(status_id: StringName) -> void:
	var instance := get_status(status_id)
	if instance == null:
		return
	active_statuses.erase(status_id)
	if instance._effects_applied:
		instance._effects_applied = false
		_remove_status_effect(instance)

func has_status(status_id: StringName) -> bool:
	return active_statuses.has(status_id)

func get_status(status_id: StringName) -> StatusInstance:
	return active_statuses.get(status_id) as StatusInstance

func get_remaining_time(status_id: StringName) -> float:
	var instance := get_status(status_id)
	return instance.remaining_time if instance != null else 0.0

func _process(delta: float) -> void:
	if not enabled:
		return
	# 快照与身份检查确保回调中新建的实例不受旧实例流程影响。
	for instance: StatusInstance in active_statuses.values():
		if active_statuses.get(instance.status_id) != instance or not instance._effects_applied:
			continue
		var active_delta := delta if instance.remaining_time < 0.0 else minf(delta, instance.remaining_time)
		if instance.remaining_time >= 0.0:
			instance.remaining_time = maxf(instance.remaining_time - delta, 0.0)
		instance.update(self, active_delta)
		if active_statuses.get(instance.status_id) == instance and instance.remaining_time == 0.0:
			remove_status(instance.status_id)

func save() -> Dictionary:
	var entries: Array[Dictionary] = []
	for instance: StatusInstance in active_statuses.values():
		entries.append(instance.save())
	return {"statuses": entries}

func restore(data: Dictionary) -> void:
	for status_id: StringName in active_statuses.keys():
		remove_status(status_id)
	for entry: Dictionary in data.get("statuses", []):
		var status_id: StringName = entry["status_id"]
		var instance := Global.game.status_manager.create_status(status_id)
		if instance == null:
			push_warning("跳过存档中未注册的状态：%s。" % status_id)
			continue
		instance.restore(entry)
		if instance.remaining_time != 0.0:
			active_statuses[status_id] = instance
	add_post_restore(func(_context: RestoreContext) -> void:
		for instance: StatusInstance in active_statuses.values():
			if active_statuses.get(instance.status_id) != instance or instance._effects_applied:
				continue
			instance._effects_applied = true
			_apply_status_effect(instance)
	)

func _apply_status_effect(instance: StatusInstance) -> void:
	instance.apply(self)

func _update_status_effect(instance: StatusInstance, info: Dictionary) -> void:
	instance.on_updated(self, info)

func _remove_status_effect(instance: StatusInstance) -> void:
	instance.remove(self)
