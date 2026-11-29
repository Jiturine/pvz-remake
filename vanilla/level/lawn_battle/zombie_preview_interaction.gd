class_name ZombiePreviewInteraction extends Control
## 选卡期间的预览交互；僵尸本体和提示控件不处理命中与导航。

signal almanac_requested(entry_id: StringName)

@export var tooltip_anchor: Control
@export var hover_tooltip: HoverTooltip
@export var left_boundary: Control

var _preview: ZombiePreview
var _can_interact: Callable
var _hovered: Zombie
var _entry: AlmanacEntry

func _process(_delta: float) -> void:
	_refresh_hover(get_viewport().get_mouse_position())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_refresh_hover(event.position)
		if _hovered != null and _can_view_entry():
			var entry_id := _entry.entry_id
			clear_hover()
			get_viewport().set_input_as_handled()
			almanac_requested.emit(entry_id)

func configure(preview: ZombiePreview, can_interact: Callable) -> void:
	_preview = preview
	_can_interact = can_interact

func stop() -> void:
	clear_hover()
	_preview = null
	_can_interact = Callable()

func clear_hover() -> void:
	_hovered = null
	_entry = null
	hover_tooltip.hide_tooltip()

func _refresh_hover(screen_position: Vector2) -> void:
	if not _is_interactive():
		clear_hover()
		return
	var zombie := _preview.hit_test(screen_position)
	if zombie == null:
		clear_hover()
		return
	_hovered = zombie
	_entry = _preview.get_almanac_entry(zombie)
	var text := _entry.display_name if _entry != null else "僵尸"
	if _can_view_entry():
		text += "\n点击查看"
	if hover_tooltip.text != text:
		hover_tooltip.set_text(text)
	hover_tooltip.show_tooltip()
	var rect := _preview.get_screen_rect(zombie)
	var anchor := Vector2(rect.get_center().x + 5.0, rect.end.y - 10.0)
	var bounds := get_viewport_rect()
	var half_width := hover_tooltip.size.x * 0.5
	var left := left_boundary.get_global_rect().end.x if is_instance_valid(left_boundary) else bounds.position.x
	anchor.x = clampf(anchor.x, left + half_width, maxf(left + half_width, bounds.end.x - half_width))
	anchor.y = clampf(anchor.y, bounds.position.y, bounds.end.y - hover_tooltip.size.y)
	tooltip_anchor.global_position = anchor

func _is_interactive() -> bool:
	if _preview == null or not _can_interact.is_valid() or not _can_interact.call() \
			or get_tree().paused or not is_visible_in_tree():
		return false
	for panel_name in [&"almanac", &"dialog", &"options_menu_in_game"]:
		if Global.ui_manager.get_panel(panel_name) != null:
			return false
	# GUI 覆盖区域优先，不透过种子栏、选卡面板及其他控件命中僵尸。
	return get_viewport().gui_get_hovered_control() == null

func _can_view_entry() -> bool:
	var profile := Global.game.player_manager.current_profile
	return _entry != null and _hovered.entity_id != &"giga_gargantuar" \
		and profile != null and (profile.finished_adventure_count > 0 or profile.adventure_level >= 15) \
		and _entry.is_unlocked()
