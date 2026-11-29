class_name StatusManager extends RefCounted
## 所有状态的管理器

var _statuses: Dictionary[StringName, Dictionary] = {}

func register_status(status_id: StringName, script: Script, defaults: Dictionary = {}) -> void:
	if _statuses.has(status_id):
		push_error("状态 '%s' 已注册。" % status_id)
		return
	_statuses[status_id] = {"script": script, "defaults": defaults.duplicate(true)}

func unregister_status(status_id: StringName) -> void:
	_statuses.erase(status_id)

func create_status(status_id: StringName) -> StatusInstance:
	if not _statuses.has(status_id):
		return null
	var entry := _statuses[status_id]
	var instance := (entry.script as Script).new() as StatusInstance
	instance.status_id = status_id
	instance.initialize(entry.defaults.duplicate(true))
	return instance
