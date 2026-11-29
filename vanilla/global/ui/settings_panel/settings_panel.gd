class_name SettingsPanel extends BasePanel
## 详细设置面板

@export var content: VBoxContainer

@export var close_button: Button

@export var gameplay_tab: TextureButton

@export var video_tab: TextureButton

@export var audio_tab: TextureButton

@export var control_tab: TextureButton

@export var mod_tab: TextureButton

@export var checkbox_row_scene: PackedScene

@export var slider_row_scene: PackedScene

@export var options_row_scene: PackedScene

@export var text_row_scene: PackedScene

@export var input_row_scene: PackedScene

@export var mod_option_button_scene: PackedScene

@export var message_scene: PackedScene

var _listening_action: StringName
var _listening_button: Button


func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"tap")
	_select_category(gameplay_tab, BaseSetting.Category.Gameplay)

func _input(event: InputEvent) -> void:
	# Esc键退出
	if _listening_action.is_empty() and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Global.settings.save()
		request_close()
		get_viewport().set_input_as_handled()
		return

	# 排除非法输入
	if _listening_action.is_empty() or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return

	Global.settings.set_value(_listening_action, [event])
	_listening_button.text = event.as_text()
	_finish_listening()
	get_viewport().set_input_as_handled()

# 所有设置分类
func _tabs() -> Array[TextureButton]:
	return [gameplay_tab, video_tab, audio_tab, control_tab, mod_tab]

# 选择某个设置分类的标签
func _select_tab(selected: TextureButton) -> void:
	for tab in _tabs():
		tab.set_pressed_no_signal(tab == selected)

# 选择某个设置分类
func _select_category(tab: TextureButton, category: BaseSetting.Category) -> void:
	_select_tab(tab)
	_show_category(category)

func _show_category(category: BaseSetting.Category) -> void:
	_clear_content()
	for definition in Global.settings.get_settings(category):
		_add_setting_row(definition)

func _show_mods() -> void:
	_clear_content()
	var providers := Global.settings.get_providers()
	providers.erase(&"vanilla")
	if providers.is_empty():
		_add_message("当前没有 Mod 注册设置。")
		return

	var selector := mod_option_button_scene.instantiate() as OptionButton
	for provider: StringName in providers:
		selector.add_item(provider)
	selector.item_selected.connect(func(index: int): _show_mod_provider(providers[index]))
	content.add_child(selector)
	_show_mod_provider(providers[0])

func _show_mod_provider(provider: StringName) -> void:
	while content.get_child_count() > 1:
		content.get_child(1).free()
	if Global.settings.custom_pages.has(provider):
		content.add_child(Global.settings.custom_pages[provider].instantiate())
		return
	var settings := Global.settings.get_provider_settings(provider)
	if settings.is_empty():
		_add_message("此 Mod 没有注册设置。")
	for definition in settings:
		_add_setting_row(definition)

func _add_setting_row(definition: BaseSetting) -> void:
	var row: HBoxContainer
	if definition is BoolSetting:
		var setting := definition as BoolSetting
		row = _instantiate_row(checkbox_row_scene, definition.label)
		var toggle := row.get_node("CheckBox") as CheckBox
		toggle.set_pressed_no_signal(Global.settings.get_value(setting.id))
		toggle.toggled.connect(func(value: bool): Global.settings.set_value(setting.id, value))
	elif definition is IntSetting or definition is FloatSetting:
		var minimum: float
		var maximum: float
		var step: float
		if definition is IntSetting:
			var setting := definition as IntSetting
			minimum = setting.minimum
			maximum = setting.maximum
			step = setting.step
		else:
			var setting := definition as FloatSetting
			minimum = setting.minimum
			maximum = setting.maximum
			step = setting.step
		row = _instantiate_row(slider_row_scene, definition.label)
		var slider := row.get_node("HSlider") as HSlider
		slider.min_value = minimum
		slider.max_value = maximum
		slider.step = step
		slider.set_value_no_signal(Global.settings.get_value(definition.id))
		slider.value_changed.connect(func(value: float): Global.settings.set_value(definition.id, value))
	elif definition is ChoiceSetting:
		var setting := definition as ChoiceSetting
		row = _instantiate_row(options_row_scene, definition.label)
		var choices := row.get_node("OptionButton") as OptionButton
		for choice in setting.choices:
			choices.add_item(choice)
		choices.select(setting.choices.find(Global.settings.get_value(setting.id)))
		choices.item_selected.connect(func(index: int): Global.settings.set_value(setting.id, setting.choices[index]))
	elif definition is StringSetting:
		var setting := definition as StringSetting
		row = _instantiate_row(text_row_scene, definition.label)
		var edit := row.get_node("LineEdit") as LineEdit
		edit.text = Global.settings.get_value(setting.id)
		edit.text_changed.connect(func(value: String): Global.settings.set_value(setting.id, value))
	elif definition is InputSetting:
		var setting := definition as InputSetting
		row = _instantiate_row(input_row_scene, definition.label)
		var button := row.get_node("BindButton") as Button
		button.text = _input_text(setting.id)
		button.pressed.connect(_listen_for_input.bind(setting.id, button))
		var reset := row.get_node("ResetButton") as Button
		reset.pressed.connect(func():
			Global.settings.reset_value(setting.id)
			button.text = _input_text(setting.id)
		)

	if not definition.description.is_empty():
		(row.get_node("Label/Tooltip") as HoverTooltip).set_text(definition.description)

func _instantiate_row(scene: PackedScene, label_text: String) -> HBoxContainer:
	var row := scene.instantiate() as HBoxContainer
	(row.get_node("Label") as Label).text = label_text
	content.add_child(row)
	var label := row.get_node("Label") as Label
	var hint := label.get_node("Tooltip") as HoverTooltip
	label.mouse_entered.connect(hint.show_tooltip)
	label.mouse_exited.connect(hint.hide_tooltip)
	row.visibility_changed.connect(hint.hide_tooltip)
	hint.hide_tooltip()
	return row

func _add_message(text: String) -> void:
	var label := message_scene.instantiate() as Label
	label.text = text
	content.add_child(label)

func _listen_for_input(id: StringName, button: Button) -> void:
	_listening_action = id
	_listening_button = button
	button.text = "请按下按键…"

func _finish_listening() -> void:
	_listening_action = &""
	_listening_button = null

func _input_text(id: StringName) -> String:
	var events := InputMap.action_get_events(id)
	return "未绑定" if events.is_empty() else events[0].as_text()

func _clear_content() -> void:
	_finish_listening()
	for child in content.get_children():
		child.free()

func _on_gameplay_tab_pressed() -> void:
	_select_tab(gameplay_tab)
	_show_category(BaseSetting.Category.Gameplay)

func _on_video_tab_pressed() -> void:
	_select_tab(video_tab)
	_show_category(BaseSetting.Category.Video)

func _on_audio_tab_pressed() -> void:
	_select_tab(audio_tab)
	_show_category(BaseSetting.Category.Audio)

func _on_control_tab_pressed() -> void:
	_select_tab(control_tab)
	_show_category(BaseSetting.Category.Control)

func _on_mod_tab_pressed() -> void:
	_select_tab(mod_tab)
	_show_mods()

func _on_close_button_pressed():
	Global.settings.save()
	request_close()
