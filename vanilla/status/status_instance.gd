class_name StatusInstance extends RefCounted
## 目标独立持有的状态实例

var status_id: StringName

## 状态的总持续时间
var duration := 0.0

## 状态的剩余持续时间
var remaining_time := 0.0

var _effects_applied := false
var _drop_source: WeakRef
var _drop_method: StringName
var _drop_arguments: Array = []

var effect_id: StringName:
	get:
		return StringName("status:%s" % status_id)

func initialize(config: Dictionary) -> void:
	duration = config.get("duration", duration)

func refresh(info: Dictionary) -> void:
	var incoming: float = info.get("duration", duration)
	if info.get("reset_time", false):
		remaining_time = incoming
	elif remaining_time < 0.0 or incoming < 0.0:
		remaining_time = -1.0
	else:
		remaining_time = maxf(remaining_time, incoming)

func apply(_target_comp: StatusComponent) -> void:
	pass

func on_updated(_target_comp: StatusComponent, _info: Dictionary) -> void:
	pass

## 每次成功施加的即时行为；恢复存档不重放。
func on_inflicted(_target_comp: StatusComponent, _info: Dictionary) -> void:
	pass

func update(_target_comp: StatusComponent, _delta: float) -> void:
	pass

func remove(_target_comp: StatusComponent) -> void:
	pass

func save() -> Dictionary:
	return {
		"status_id": status_id, 
		"duration": duration, 
		"remaining_time": remaining_time
	}

func restore(data: Dictionary) -> void:
	duration = data.get("duration", duration)
	remaining_time = data.get("remaining_time", 0.0)


## 状态自行订阅宿主的部件事件；弱引用避免状态持有已销毁的实体。
func _connect_drop_items(target_comp: StatusComponent, callback: Callable) -> void:
	var source := Component.get_comp(target_comp.get_parent(), ZombieDropComponent) as ZombieDropComponent
	if source == null:
		return
	assert(callback.get_object() == self, "部件回调必须属于当前状态实例。")
	if _drop_source != null and _drop_source.get_ref() == source \
			and _drop_method == callback.get_method() and _drop_arguments == callback.get_bound_arguments():
		return
	_disconnect_drop_items()
	_drop_source = weakref(source)
	# 不在实例内保存指向自身的 Callable，避免 RefCounted 自引用。
	_drop_method = callback.get_method()
	_drop_arguments = callback.get_bound_arguments()
	source.item_dropped.connect(callback)


func _disconnect_drop_items() -> void:
	var source := _drop_source.get_ref() as ZombieDropComponent if _drop_source != null else null
	if source != null and not _drop_method.is_empty():
		var callback := Callable(self, _drop_method).bindv(_drop_arguments)
		if source.item_dropped.is_connected(callback):
			source.item_dropped.disconnect(callback)
	_drop_source = null
	_drop_method = &""
	_drop_arguments = []
