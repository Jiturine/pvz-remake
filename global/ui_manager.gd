class_name UIManager extends Node
## UI面板管理器

var panel_dict: Dictionary[StringName, PackedScene]
var opened_panels: Dictionary[int, BasePanel]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func register_panel(panel_name: StringName, scene: PackedScene) -> void:
	panel_dict[panel_name] = scene

func open_panel(panel_name: StringName, data: Dictionary = {}) -> BasePanel:
	if not panel_dict.has(panel_name):
		push_error("面板 '%s' 未注册！" % panel_name)
		return null
	var panel: BasePanel = panel_dict[panel_name].instantiate()
	panel.setup(data)
	var id := panel.get_instance_id()
	opened_panels[id] = panel
	panel.set_meta("_panel_name", panel_name)
	panel.close_requested.connect(close_panel_instance.bind(panel), CONNECT_ONE_SHOT)
	panel.tree_exiting.connect(func() -> void:
		opened_panels.erase(id)
	, CONNECT_ONE_SHOT)
	# _ready 执行前完成登记和连接，允许面板在初始化时请求关闭。
	add_child(panel)
	return panel

func close_panel_instance(panel: BasePanel) -> void:
	var id := panel.get_instance_id()
	if not opened_panels.has(id):
		return
	opened_panels.erase(id)
	panel.queue_free()

func close_panel(panel_name: StringName) -> void:
	for id in opened_panels.keys():
		var panel := opened_panels[id]
		if panel.get_meta("_panel_name") == panel_name:
			close_panel_instance(panel)

func get_panel(panel_name: StringName) -> BasePanel:
	for panel: BasePanel in opened_panels.values():
		if panel.get_meta("_panel_name") == panel_name:
			return panel
	return null
