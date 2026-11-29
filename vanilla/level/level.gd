@abstract class_name Level extends RefCounted

## 关卡实例的生命周期，与暂停和具体玩法阶段独立。
enum Lifecycle {
	Created,
	Active,
	Completed,
	Exited,
}

## 关卡生命周期变化时触发
signal lifecycle_changed(state: Lifecycle)

## 关卡完成时触发
signal level_finished(result: StringName)

var definition: LevelDefinition
var _initial_save: Dictionary

var lifecycle := Lifecycle.Created
var completion_result: StringName
var _process_handlers: Array[Callable] = []
var _input_handlers: Array[Callable] = []

func _init(level_definition: LevelDefinition, save_data: Dictionary = {}) -> void:
	definition = level_definition
	_initial_save = save_data
	Global.pause_changed.connect(_on_global_pause_changed)

func get_level_title() -> String:
	return definition.get_display_name()


@abstract func save() -> Dictionary

@abstract func restore(data: Dictionary) -> void

func start() -> void:
	set_lifecycle(Lifecycle.Active)

func pause() -> void:
	pass

func resume() -> void:
	pass

func complete(result: StringName) -> void:
	if lifecycle == Lifecycle.Exited or not completion_result.is_empty():
		return
	completion_result = result
	set_lifecycle(Lifecycle.Completed)
	level_finished.emit(result)

func quit() -> void:
	if lifecycle == Lifecycle.Exited:
		return
	if Global.pause_changed.is_connected(_on_global_pause_changed):
		Global.pause_changed.disconnect(_on_global_pause_changed)
	for handler in _process_handlers:
		Global.remove_process_handler(handler)
	for handler in _input_handlers:
		Global.remove_input_handler(handler)
	_process_handlers.clear()
	_input_handlers.clear()
	set_lifecycle(Lifecycle.Exited)

func set_lifecycle(value: Lifecycle) -> void:
	if lifecycle == Lifecycle.Exited:
		return
	if lifecycle != value:
		lifecycle = value
		lifecycle_changed.emit(value)

## 断开指定对象的所有信号连接
func disconnect_owned_signals(source: Object) -> void:
	for entry in source.get_signal_list():
		for connection in source.get_signal_connection_list(entry.name):
			source.disconnect(entry.name, connection.callable)

func add_process_handler(handler: Callable) -> void:
	if lifecycle == Lifecycle.Exited or _process_handlers.has(handler):
		return
	_process_handlers.append(handler)
	Global.add_process_handler(handler)

func remove_process_handler(handler: Callable) -> void:
	_process_handlers.erase(handler)
	Global.remove_process_handler(handler)

func add_input_handler(handler: Callable) -> void:
	if lifecycle == Lifecycle.Exited or _input_handlers.has(handler):
		return
	_input_handlers.append(handler)
	Global.add_input_handler(handler)

func remove_input_handler(handler: Callable) -> void:
	_input_handlers.erase(handler)
	Global.remove_input_handler(handler)

## 全局统一控制场景树，关卡只处理专属暂停表现。
func _on_global_pause_changed(is_paused: bool) -> void:
	if is_paused:
		pause()
	else:
		resume()


## 关卡演出的等待随设置菜单一起暂停。
func wait_for(duration: float) -> void:
	await Global.get_tree().create_timer(duration, false).timeout
