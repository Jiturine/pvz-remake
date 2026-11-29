class_name GlobalManager extends Node
## 管理各个模块，以 Global 作为全局单例

## 全局场景树暂停状态变化时通知订阅者。
signal pause_changed(is_paused: bool)

var scene_manager: SceneManager

var ui_manager: UIManager

var command_manager: CommandManager

var audio_manager: AudioManager

var mod_manager: ModManager

var settings: SettingsManager

var gizmo_manager: GizmoManager

## 公共注册表先于 Mod 创建，由各内容模块注册具体实现。
var component_registry: ComponentRegistry
var entity_registry: EntityRegistry




var game: GameManager

var _process_handlers: Array[Callable] = []

var _input_handlers: Array[Callable] = []

func _process(delta: float) -> void:
	for handler in _process_handlers:
		handler.call(delta)

func _unhandled_input(event: InputEvent) -> void:
	for handler in _input_handlers:
		handler.call(event)

func _ready():
	# 设置必须早于 Mod 创建：SettingsManager 先读取存档，随后 Mod 注册定义时才能恢复并应用值。
	settings = SettingsManager.new()
	settings.initialize()

	scene_manager = SceneManager.new()
	add_child(scene_manager)

	ui_manager = UIManager.new()
	add_child(ui_manager)

	command_manager = CommandManager.new()
	command_manager.initialize()

	audio_manager = AudioManager.new()
	add_child(audio_manager)

	component_registry = ComponentRegistry.new()
	entity_registry = EntityRegistry.new()
	mod_manager = ModManager.new()

	gizmo_manager = GizmoManager.new()
	add_child(gizmo_manager)

	mod_manager.discover_all_mods()
	await mod_manager.activate_all_mods()

func _exit_tree() -> void:
	if settings: settings.save()

func add_process_handler(handler: Callable) -> void:
	if not _process_handlers.has(handler):
		_process_handlers.append(handler)

func remove_process_handler(handler: Callable) -> void:
	_process_handlers.erase(handler)

func add_input_handler(handler: Callable) -> void:
	if not _input_handlers.has(handler):
		_input_handlers.append(handler)

func remove_input_handler(handler: Callable) -> void:
	_input_handlers.erase(handler)

func get_scene_root() -> Node:
	return get_tree().current_scene

func wait_one_frame():
	await get_tree().process_frame

func wait_for(time: float):
	await get_tree().create_timer(time).timeout

func pause() -> void:
	get_tree().paused = true
	pause_changed.emit(true)

func unpause() -> void:
	get_tree().paused = false
	pause_changed.emit(false)
