class_name SelectPlayerMenu extends BasePanel
## 切换玩家档案的菜单

var _selected_id: StringName

# 面板都是UIManager的独立实例；列表退出时关闭尚未结束的附属交互。
var _interaction_panels: Array[CanvasLayer] = []

@export var dialog_background: Control

@export var rename_button: TextureButton

@export var delete_button: TextureButton

@export var confirm_button: TextureButton

@export var cancel_button: TextureButton

@export var player_name_label_container: VBoxContainer

@export var player_name_label_scene: PackedScene

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"gravebutton")
	_selected_id = Global.game.player_manager.current_profile.profile_id
	_refresh()

func _refresh() -> void:
	for child in player_name_label_container.get_children():
		player_name_label_container.remove_child(child)
		child.queue_free()
	var profiles := Global.game.player_manager.list_profiles()
	var group := ButtonGroup.new()
	for profile in profiles:
		var row := player_name_label_scene.instantiate()
		player_name_label_container.add_child(row)
		var button := row.get_node("Button") as Button
		button.text = profile.display_name
		button.button_group = group
		button.button_pressed = profile.profile_id == _selected_id
		button.pressed.connect(func(): _selected_id = profile.profile_id)
		button.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
				_selected_id = profile.profile_id
				_on_confirm_button_pressed()
		)
	if profiles.size() < 8:
		var row := player_name_label_scene.instantiate()
		player_name_label_container.add_child(row)
		var button := row.get_node("Button") as Button
		button.text = "（创建新用户）"
		button.toggle_mode = false
		button.pressed.connect(func(): _open_name_editor(true))
	delete_button.disabled = profiles.size() <= 1


func _open_name_editor(creating: bool) -> void:
	var name_value := ""
	if not creating:
		for profile in Global.game.player_manager.list_profiles():
			if profile.profile_id == _selected_id: name_value = profile.display_name
	var editor := _open_interaction(&"rename_player_panel", {
		"title": "新建用户" if creating else "重命名用户", 
		"name": name_value,
	}) as RenamePlayerPanel
	editor.submitted.connect(_save_name.bind(creating, _selected_id, editor))


func _save_name(value: String, creating: bool, id: StringName, editor: RenamePlayerPanel) -> void:
	var message := Global.game.player_manager.validate_name(value, &"" if creating else id)
	if not message.is_empty():
		_show_error(message, editor)
		return
	var error := Global.game.player_manager.create_profile(value) if creating else Global.game.player_manager.rename_profile(id, value)
	if not _check_error(error): return
	Global.ui_manager.close_panel_instance(editor)
	if creating: _selected_id = Global.game.player_manager.current_profile.profile_id
	_refresh()


func _check_error(error: Error) -> bool:
	if error == OK: return true
	push_error("档案操作失败：" + error_string(error))
	return false

func _show_error(message: String, editor: RenamePlayerPanel) -> void:
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": "提示",
		"content": message,
		"button_count": 1,
		"button_text": "确认"
	}) as Dialog
	dialog.layer = editor.layer + 1
	_interaction_panels.append(dialog)
	dialog.tree_exited.connect(func() -> void:
		_interaction_panels.erase(dialog)
		if is_instance_valid(editor) and editor.is_inside_tree():
			editor.focus_input()
	, CONNECT_ONE_SHOT)
	dialog.single_button_pressed.connect(func(): Global.ui_manager.close_panel_instance(dialog))

# 隐藏被覆盖的内容但保留其全屏输入遮挡，防止点击穿透到首页。
func _open_interaction(id: StringName, data: Dictionary) -> CanvasLayer:
	dialog_background.hide()
	var panel := Global.ui_manager.open_panel(id, data) as CanvasLayer
	panel.layer = layer + 1
	_interaction_panels.append(panel)
	panel.tree_exited.connect(func():
		_interaction_panels.erase(panel)
		if is_inside_tree() and is_instance_valid(dialog_background):
			dialog_background.show()
	, CONNECT_ONE_SHOT)
	return panel

func _exit_tree() -> void:
	for panel in _interaction_panels.duplicate():
		if is_instance_valid(panel): Global.ui_manager.close_panel_instance(panel)

func _on_rename_button_pressed():
	_open_name_editor(false)

func _on_delete_button_pressed():
	var id := _selected_id
	var name_value := ""
	for profile in Global.game.player_manager.list_profiles():
		if profile.profile_id == id: name_value = profile.display_name
	var dialog := _open_interaction(&"dialog", {
		"title": "删除用户",
		"content": "确定删除用户“%s”？" % name_value,
		"button_count": 2,
		"button_text": ["删除", "取消"]
	}) as Dialog
	dialog.right_button_pressed.connect(func(): Global.ui_manager.close_panel_instance(dialog))
	dialog.left_button_pressed.connect(func():
		var error := Global.game.player_manager.archive_profile(id)
		if error != OK:
			push_error("删除档案失败：" + error_string(error))
			return
		Global.ui_manager.close_panel_instance(dialog)
		_selected_id = Global.game.player_manager.current_profile.profile_id
		_refresh()
	)

func _on_confirm_button_pressed():
	if _check_error(Global.game.player_manager.select_profile(_selected_id)):
		request_close()

func _on_cancel_button_pressed():
	request_close()
