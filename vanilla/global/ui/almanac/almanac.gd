class_name Almanac extends BasePanel
## 图鉴页面

## 图鉴主页面
@export var index_page: Control

## 植物分类页面
@export var plant_page: Control

## 僵尸分类页面
@export var zombie_page: Control

## 详情页面
@export var detail_page: Control

@export_group("首页搜索")
@export var global_search_input: LineEdit
@export var global_results_scroll: ScrollContainer
@export var global_results: VBoxContainer
@export var global_result_template: Button

@export_group("首页装饰")
@export var index_plant_preview_host: AlmanacPreview
@export var index_zombie_preview_host: AlmanacPreview

@export_group("植物分类页面")
@export var plant_search_input: LineEdit
@export var plant_card_grid_container: GridContainer
@export var plant_name_label: Label
@export var plant_description_label: RichTextLabel
@export var plant_entry_preview: AlmanacPreview
@export var plant_detail_button: Button

@export_group("僵尸分类页面")
@export var zombie_search_input: LineEdit
@export var zombie_grid: GridContainer
@export var zombie_name_label: Label
@export var zombie_description: RichTextLabel
@export var zombie_entry_preview: AlmanacPreview
@export var zombie_detail_button: Button

@export_group("详情页面")
@export var article_host: VBoxContainer
@export var detail_scroll: ScrollContainer
@export var detail_title: Label
@export var contents_scroll: ScrollContainer
@export var contents: VBoxContainer
@export var contents_template: MarginContainer
@export var detail_preview: Control
@export var detail_entry_preview: AlmanacPreview
@export var detail_preview_frame: TextureRect
@export var detail_plant_frame: Texture2D
@export var detail_zombie_frame: Texture2D

var _setup_data := {}

var _current_entry: AlmanacEntry

## 历史保存离开页面时的状态（条目、查询、滚动和折叠），而不是保存旧 UI 节点。
var _history: Array[Dictionary] = []

const SECTION_VIEW := preload("res://vanilla/global/ui/almanac/pages/section.tscn")
var section_controls: Dictionary[StringName, Control] = {}
## 异步等待布局时用版本号丢弃旧页面尚未执行的滚动请求。
var _navigation_revision := 0

func setup(data: Dictionary) -> void:
	_setup_data = data.duplicate()

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"tap")
	Global.game.almanac_manager.changed.connect(_on_manager_changed)
	Global.game.player_manager.profile_changed.connect(_on_manager_changed)
	Global.game.player_manager.statistics_changed.connect(_on_manager_changed)
	_populate_plant_cards()
	_populate_zombie_list()
	var entry_id := StringName(_setup_data.get("entry_id", &""))
	if not entry_id.is_empty():
		_current_entry = Global.game.almanac_manager.get_entry(entry_id)
	match StringName(_setup_data.get("page", &"index")):
		&"plant": switch_to_plant_page()
		&"zombie": switch_to_zombie_page()
		_: switch_to_index_page()

# 生成植物分类页面的植物卡片
func _populate_plant_cards() -> void:
	_clear_children(plant_card_grid_container)
	for result in Global.game.almanac_manager.search(plant_search_input.text):
		if not result.entry is AlmanacPlantEntry:
			continue
		var entry := result.entry as AlmanacPlantEntry
		var card := Global.game.card_manager.create_plant_card(entry.card_id, &"classic")
		if card:
			card.custom_minimum_size = Vector2(50, 70)
			card.card_pressed.connect(_show_plant.bind(entry))
			plant_card_grid_container.add_child(card)
			LawnAudio.button(card.button)

# 生成僵尸分类页面的僵尸缩略窗口
func _populate_zombie_list() -> void:
	# 缩略图与边框由条目自己的场景提供；这里只连接点击。
	_clear_children(zombie_grid)
	var query := zombie_search_input.text
	for result in Global.game.almanac_manager.search(query):
		if not result.entry is AlmanacZombieEntry:
			continue
		var entry := result.entry as AlmanacZombieEntry
		var item := entry.window_scene.instantiate() as ZombieWindow
		LawnAudio.button(item.button)
		item.button.pressed.connect(_show_zombie.bind(entry))
		zombie_grid.add_child(item)

## 切换到植物分类页面
func switch_to_plant_page() -> void:
	_show_only(plant_page)
	if _current_entry is AlmanacPlantEntry and _current_entry.is_unlocked():
		_show_plant(_current_entry)
	else:
		_current_entry = null
		for entry in Global.game.almanac_manager.get_entries():
			if entry is AlmanacPlantEntry:
				_show_plant(entry)
				break

## 切换到僵尸分类页面
func switch_to_zombie_page() -> void:
	_show_only(zombie_page)
	if _current_entry is AlmanacZombieEntry and _current_entry.is_unlocked():
		_show_zombie(_current_entry)
	else:
		_current_entry = null
		for entry in Global.game.almanac_manager.get_entries():
			if entry is AlmanacZombieEntry:
				_show_zombie(entry)
				break

## 切换到主页面
func switch_to_index_page() -> void:
	_show_only(index_page)
	_populate_index_previews()

# 生成主页面的随机植物和僵尸预览
func _populate_index_previews() -> void:
	index_plant_preview_host.clear()
	index_zombie_preview_host.clear()
	var plants: Array[AlmanacEntry] = []
	var zombies: Array[AlmanacEntry] = []
	for entry in Global.game.almanac_manager.get_entries():
		if entry.preview == null and entry.entity_id.is_empty():
			continue
		if entry is AlmanacPlantEntry:
			plants.append(entry)
		elif entry is AlmanacZombieEntry:
			zombies.append(entry)
	if not plants.is_empty():
		index_plant_preview_host.show_entry(plants.pick_random())
	if not zombies.is_empty():
		index_zombie_preview_host.show_entry(zombies.pick_random())

func _show_only(page: Control) -> void:
	_navigation_revision += 1
	if page != detail_page:
		_history.clear()
	for preview in [index_plant_preview_host, index_zombie_preview_host,
			plant_entry_preview, zombie_entry_preview, detail_entry_preview]:
		preview.clear()
	index_page.visible = page == index_page
	plant_page.visible = page == plant_page
	zombie_page.visible = page == zombie_page
	detail_page.visible = page == detail_page
	_clear_children(article_host)
	_clear_children(contents, contents_template)
	section_controls.clear()
	plant_name_label.text = ""
	plant_description_label.text = ""
	zombie_name_label.text = ""
	zombie_description.text = ""
	plant_detail_button.disabled = true
	zombie_detail_button.disabled = true

func _show_plant(entry: AlmanacPlantEntry) -> void:
	if not entry.is_unlocked():
		return
	_current_entry = entry
	plant_detail_button.disabled = false
	plant_name_label.text = entry.display_name
	plant_description_label.text = entry.overview_text()
	plant_entry_preview.show_entry(entry)

func _show_zombie(entry: AlmanacZombieEntry) -> void:
	if not entry.is_unlocked():
		return
	_current_entry = entry
	zombie_detail_button.disabled = false
	zombie_name_label.text = entry.display_name
	zombie_description.text = entry.overview_text()
	zombie_entry_preview.show_entry(entry)

func _open_current_detail() -> void:
	if _current_entry:
		var state := {"page": ("plant" if _current_entry is AlmanacPlantEntry else "zombie" if _current_entry is AlmanacZombieEntry else "index"), "entry_id": _current_entry.entry_id}
		if _current_entry is AlmanacPlantEntry: state.query = plant_search_input.text
		if _current_entry is AlmanacZombieEntry: state.query = zombie_search_input.text
		_open_entry(_current_entry.entry_id, &"", state)

## Detail 中的布局常驻场景，跳转只替换正文、目录项和预览实例。
func _show_detail(entry: AlmanacEntry, section_id: StringName = &"") -> void:
	if not entry.is_unlocked():
		switch_to_index_page()
		return
	_show_only(detail_page)
	_current_entry = entry
	detail_title.text = entry.display_name
	var anchor_position := detail_entry_preview.subject_position
	var source_preview: AlmanacPreview
	var source_frame: Control
	detail_preview_frame.texture = detail_plant_frame
	if entry is AlmanacPlantEntry:
		source_preview = plant_entry_preview
		source_frame = plant_name_label.get_parent()
	elif entry is AlmanacZombieEntry:
		source_preview = zombie_entry_preview
		source_frame = zombie_name_label.get_parent()
		detail_preview_frame.texture = detail_zombie_frame
	detail_preview.custom_minimum_size.y = detail_preview_frame.texture.get_height()
	if source_preview:
		# 复制相对于外框的位置，背景、主体锚点和条目偏移一起保持一致。
		detail_entry_preview.position = source_preview.position - source_frame.position
		detail_entry_preview.size = source_preview.size
		# 详情框没有下方的正文底板，预览需在框底阴影之前裁掉。
		detail_entry_preview.size.y = minf(source_preview.size.y,
			detail_preview.custom_minimum_size.y - 24.0 - detail_entry_preview.position.y)
		anchor_position = source_preview.subject_position
	else:
		detail_entry_preview.position = Vector2(62, -24)
	detail_preview.visible = detail_entry_preview.show_entry(entry, anchor_position)
	var sections := Global.game.almanac_manager.get_resolved_sections(entry.entry_id)
	if not entry.summary.is_empty():
		article_host.add_child(_text(entry.summary))
	_render_sections(sections, article_host)
	contents_scroll.visible = not sections.is_empty()
	if sections.is_empty() and entry.summary.is_empty():
		push_warning("图鉴条目缺少正文：%s" % entry.entry_id)
	detail_scroll.scroll_vertical = 0
	contents_scroll.scroll_vertical = 0
	if not section_id.is_empty():
		_focus_section(section_id)


## 正文与目录在同一次递归中生成。章节树已经合并，不需要反查父节点或 Mod 锚点。
func _render_sections(sections: Array[AlmanacSection], parent: VBoxContainer, depth: int = 0) -> void:
	for section in sections:
		var wrapper := SECTION_VIEW.instantiate() as VBoxContainer
		wrapper.set_meta("section_id", section.section_id)
		section_controls[section.section_id] = wrapper
		parent.add_child(wrapper)
		var header := wrapper.get_node("Header") as Button
		var content := wrapper.get_node("Content") as VBoxContainer
		header.text = "▼ " + section.title
		header.toggled.connect(func(open: bool):
			content.visible = open
			header.text = ("▼ " if open else "▶ ") + section.title)
		var item := contents_template.duplicate() as MarginContainer
		item.show()
		item.add_theme_constant_override("margin_left", mini(depth, 8) * 16)
		var button := item.get_node("Button") as Button
		button.text = section.title
		button.pressed.connect(_focus_section.bind(section.section_id))
		contents.add_child(item)
		for part in section.content:
			if part.scene == null:
				content.add_child(_text(part.text))
			else:
				var instance := part.scene.instantiate() as Control
				instance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				content.add_child(instance)
				# 自定义根节点先初始化，可在此创建自己的子控件。
				if instance.has_method("setup_wiki"):
					instance.call("setup_wiki", _current_entry)
				_prepare_rich_text(instance)
		_render_sections(section.sections, content, depth + 1)

## 为自定义场景的文字链接接入统一导航；正文直接由 Godot 原生 BBCode 渲染。
func _prepare_rich_text(node: Node) -> void:
	if node.has_signal("meta_clicked") and not node.is_connected("meta_clicked", _on_rich_meta_clicked):
		node.connect("meta_clicked", _on_rich_meta_clicked)
	for child in node.get_children():
		_prepare_rich_text(child)

func _text(body: String) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.text = body
	rich.meta_clicked.connect(_on_rich_meta_clicked)
	return rich

## 仅保存阅读状态，不保留旧 UI。嵌入场景自己的滚动区也一并恢复。
func _capture_content_state() -> Dictionary:
	var collapsed: Array[StringName] = []
	for id in section_controls:
		if not (section_controls[id].get_node("Header") as Button).button_pressed:
			collapsed.append(id)
	var scrolls := {}
	for scroll: ScrollContainer in detail_page.find_children("*", "ScrollContainer", true, false):
		scrolls[get_path_to(scroll)] = scroll.scroll_vertical
	return {"collapsed": collapsed, "scrolls": scrolls}


func _restore_content_state(state: Dictionary) -> void:
	for id in state.get("collapsed", []):
		if section_controls.has(id):
			(section_controls[id].get_node("Header") as Button).button_pressed = false
	var revision := _navigation_revision
	await get_tree().process_frame
	await get_tree().process_frame
	if revision != _navigation_revision: return
	for path in state.get("scrolls", {}):
		var scroll := get_node_or_null(path) as ScrollContainer
		if scroll != null:
			scroll.scroll_vertical = int(state.scrolls[path])


func _article_state() -> Dictionary:
	return {
		"page": "detail", "entry_id": _current_entry.entry_id,
		"content": _capture_content_state(),
	}


func _navigate_to_entry(entry_id: StringName, section_id: StringName = &"") -> void:
	var state := _article_state() if _current_entry != null and detail_page.visible else {"page": "index"}
	_open_entry(entry_id, section_id, state)


## 打开和返回都集中在本页面：入栈的是“返回后如何恢复页面”，不是目标条目。
func _open_entry(entry_id: StringName, section_id: StringName = &"", return_state: Dictionary = {}) -> void:
	var entry := Global.game.almanac_manager.get_entry(entry_id)
	if entry == null:
		return
	if not return_state.is_empty():
		_history.append(return_state.duplicate(true))
	_show_detail(entry, section_id)


func _navigate_back() -> bool:
	if _history.is_empty():
		return false
	_restore_navigation_state(_history.pop_back())
	return true


func _navigate_back_or_close_detail() -> void:
	if _navigate_back(): return
	if _current_entry and _current_entry is AlmanacPlantEntry: switch_to_plant_page()
	elif _current_entry and _current_entry is AlmanacZombieEntry: switch_to_zombie_page()
	else: switch_to_index_page()


func _restore_navigation_state(state: Dictionary) -> void:
	var page := str(state.get("page", "index"))
	var entry := Global.game.almanac_manager.get_entry(StringName(state.get("entry_id", "")))
	if page == "detail" and entry:
		_show_detail(entry, StringName(state.get("section_id", "")))
		_restore_content_state(state.get("content", {}))
	elif page == "plant":
		switch_to_plant_page()
		plant_search_input.text = str(state.get("query", ""))
		_on_search_changed(plant_search_input.text)
		if entry is AlmanacPlantEntry:
			_show_plant(entry)
	elif page == "zombie":
		switch_to_zombie_page()
		zombie_search_input.text = str(state.get("query", ""))
		_populate_zombie_list()
		if entry is AlmanacZombieEntry:
			_show_zombie(entry)
	else:
		switch_to_index_page()
		global_search_input.text = str(state.get("query", ""))
		_on_global_search_changed(global_search_input.text)
		_set_scroll_deferred(global_results_scroll, int(state.get("scroll", 0)))

# HTTP(S) 地址先确认再打开；其他链接直接按条目 ID 和可选章节锚点导航
func _on_rich_meta_clicked(meta: Variant) -> void:
	var target := str(meta)
	if target.to_lower().begins_with("http://") or target.to_lower().begins_with("https://"):
		var dialog := Global.ui_manager.open_panel(&"dialog", {
			"title": "打开外部链接",
			"content": "即将使用系统浏览器打开：\n%s" % target,
			"button_count": 2,
			"button_text": ["打开", "取消"],
		}) as Dialog
		dialog.left_button_pressed.connect(func() -> void:
			Global.ui_manager.close_panel_instance(dialog)
			OS.shell_open(target)
		)
		dialog.right_button_pressed.connect(func() -> void:
			Global.ui_manager.close_panel_instance(dialog)
		)
	else:
		var entry_id := StringName(target.get_slice("#", 0))
		var anchor := StringName(target.get_slice("#", 1))
		if entry_id.is_empty() and _current_entry != null:
			entry_id = _current_entry.entry_id
		_navigate_to_entry(entry_id, anchor)

## 定位到指定的章节；先展开祖先，再等待布局更新。
func _focus_section(section_id: StringName) -> void:
	var control := section_controls.get(section_id) as Control
	if control == null: return
	var ancestor: Node = control
	while ancestor != article_host:
		if ancestor.has_meta("section_id"):
			(ancestor.get_node("Header") as Button).button_pressed = true
		ancestor = ancestor.get_parent()
	var revision := _navigation_revision
	await get_tree().process_frame
	await get_tree().process_frame
	if revision == _navigation_revision and is_instance_valid(control) and control.is_inside_tree():
		detail_scroll.scroll_vertical += int(control.global_position.y - detail_scroll.global_position.y)


func _on_search_changed(_value: String) -> void:
	# text_changed 发出时文字已经更新；再次设置 text 会重置用户的光标位置。
	_populate_plant_cards()


func _on_zombie_search_changed(_value: String) -> void: _populate_zombie_list()


func _on_global_search_changed(value: String) -> void:
	_clear_children(global_results, global_result_template)
	var query := value.strip_edges()
	global_results_scroll.visible = not query.is_empty()
	if query.is_empty(): return
	var results := Global.game.almanac_manager.search(query)
	if results.is_empty():
		var empty_item := global_result_template.duplicate() as Button
		empty_item.text = "没有找到相关条目"
		empty_item.disabled = true
		empty_item.show()
		global_results.add_child(empty_item)
	for result in results:
		var button := global_result_template.duplicate() as Button
		button.text = "%s · %s" % [result.entry.display_name, _type_label(result.entry)]
		button.show()
		button.pressed.connect(func(): _open_entry(result.entry.entry_id, result.section_id, {
			"page": "index",
			"query": global_search_input.text,
			"scroll": global_results_scroll.scroll_vertical,
		}))
		global_results.add_child(button)


func _on_manager_changed() -> void:
	# 档案、开放规则或 Mod 内容变化后丢弃不可访问的历史状态。
	_history = _history.filter(func(state: Dictionary) -> bool:
		return not state.has("entry_id") or Global.game.almanac_manager.get_entry(state.entry_id) != null
	)
	_populate_plant_cards()
	_populate_zombie_list()
	_on_global_search_changed(global_search_input.text)
	if index_page.visible:
		_populate_index_previews()
	if _current_entry:
		var refreshed := Global.game.almanac_manager.get_entry(_current_entry.entry_id)
		if refreshed == null:
			_current_entry = null
			switch_to_index_page()
		else:
			_current_entry = refreshed
			if detail_page.visible:
				var state := _article_state()
				_show_detail(refreshed)
				_restore_content_state(state.content)
			elif refreshed is AlmanacPlantEntry and plant_page.visible:
				_show_plant(refreshed)
			elif refreshed is AlmanacZombieEntry and zombie_page.visible:
				_show_zombie(refreshed)


func _type_label(entry: AlmanacEntry) -> String:
	if entry is AlmanacPlantEntry: return "植物"
	if entry is AlmanacZombieEntry: return "僵尸"
	return "文章"


## 隐藏模板通过 preserved 留下。先移出树，再延迟释放，避免在点击信号内销毁发送者。
func _clear_children(parent: Node, preserved: Node = null) -> void:
	for child in parent.get_children():
		if child != preserved:
			parent.remove_child(child)
			child.queue_free()


func _set_scroll_deferred(scroll: ScrollContainer, value: int) -> void:
	var revision := _navigation_revision
	await get_tree().process_frame
	await get_tree().process_frame
	if revision == _navigation_revision:
		scroll.scroll_vertical = value

func _on_view_plant_button_pressed() -> void: switch_to_plant_page()
func _on_view_zombie_button_pressed() -> void: switch_to_zombie_page()
func _on_index_button_pressed() -> void: switch_to_index_page()
func _on_close_button_pressed() -> void: request_close()
