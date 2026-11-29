class_name TreeOfWisdomScene extends Node2D
## 禅境花园的智慧树场景

const SCENE_ID := &"vanilla:tree_of_wisdom"

## 智慧树被点击时触发
signal tree_clicked

## 智慧树一次成长结束后触发
signal growth_finished
signal intro_acknowledged
signal intro_closed

var _bank: ZenToolBank
var _food_effect: TreeFood
var _growing := false
var _height := 0
var _food_count := 0
var _tree_hovered := false
var _dave: CrazyDave
var _intro_waiting_for_input := false

@export var interaction_button: Button

@export var clouds: TreeOfWisdomClouds

@export var height_label: Label

@export var wisdom_label: Label

@export var tree: TreeOfWisdom

@export var wisdom_bubble: TextureRect

@export var wisdom_timer: Timer

func _ready() -> void:
	_bank = Global.ui_manager.open_panel(&"treefood_bank") as ZenToolBank
	_bank.tool_clicked.connect(func(_id: StringName) -> void:
		if not _bank.button.disabled:
			Global.audio_manager.play_sfx(&"tap2")
			_bank.set_selected(not _bank.selected))
	_bank.button.gui_input.connect(func(event: InputEvent) -> void:
		if _food_count <= 0 and not is_intro_active() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Global.audio_manager.play_sfx(&"buzzer")
	)
	_bank.selection_changed.connect(func(_selected: bool) -> void: _refresh_feed_highlight())
	interaction_button.mouse_entered.connect(_set_tree_hovered.bind(true))
	interaction_button.mouse_exited.connect(_set_tree_hovered.bind(false))
	clouds.play()
	Global.game.zen_garden.attach_wisdom_scene(self)

func _on_tree_clicked() -> void:
	if is_feed_selected():
		tree_clicked.emit()

func is_feed_selected() -> bool:
	return _bank.selected and not _bank.button.disabled

func show_wisdom(text: String, duration := 10.0) -> void:
	wisdom_label.text = text
	wisdom_bubble.visible = not text.is_empty()
	if wisdom_bubble.visible:
		wisdom_timer.start(duration)
	else:
		wisdom_timer.stop()

func refresh_stock(count: int) -> void:
	_food_count = count
	_bank.set_count(count)
	_refresh_feed_input()

func play_tree_food(effect: TreeFood) -> void:
	_food_effect = effect
	_refresh_feed_input()
	show_wisdom("")
	tree.add_child(effect)
	effect.position = Vector2(340, 300)
	effect.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	effect.start_use()

func show_height(height: int, animate: bool) -> void:
	_food_effect = null
	_height = height
	_set_height_label(height - 1 if animate else height)
	tree.show_height(height, animate)
	_growing = animate
	_update_tree_layout()
	_refresh_feed_input()
	if animate:
		show_wisdom("")
		var growth := create_tween()
		growth.tween_interval(0.65)
		growth.tween_property(height_label, "scale", Vector2.ONE * 1.2, 0.25)
		growth.tween_callback(_set_height_label.bind(height))
		growth.tween_property(height_label, "scale", Vector2.ONE, 0.1)
		growth.tween_interval(0.2)
		growth.tween_callback(_finish_growth)

func _set_height_label(height: int) -> void:
	height_label.visible = height >= 100
	height_label.text = "%d 英尺" % height
	height_label.pivot_offset = height_label.size * 0.5

func _input(event: InputEvent) -> void:
	if is_intro_active():
		if event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton
				and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			if _intro_waiting_for_input:
				_intro_waiting_for_input = false
				intro_acknowledged.emit()
				_dave.clear_message()
				_dave.leave()
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		if _bank.selected: Global.audio_manager.play_sfx(&"tap2")
		_bank.set_selected(false)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_bank.set_selected(false)

func set_store_open(open: bool) -> void:
	if open and is_instance_valid(_food_effect):
		var player := _food_effect.animation_player
		player.advance(player.current_animation_length)
	_bank.set_selected(false)
	_bank.visible = not open
	process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT

func _exit_tree() -> void:
	if is_instance_valid(_bank):
		Global.ui_manager.close_panel_instance(_bank)


func _finish_growth() -> void:
	_growing = false
	_refresh_feed_input()
	growth_finished.emit()


func is_intro_active() -> bool:
	return is_instance_valid(_dave)


func show_intro() -> void:
	_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	add_child(_dave)
	_dave.z_index = 10
	_refresh_feed_input()
	_dave.entered.connect(_show_intro_line, CONNECT_ONE_SHOT)
	_dave.left.connect(_finish_intro, CONNECT_ONE_SHOT)
	_dave.enter()


func _show_intro_line() -> void:
	_intro_waiting_for_input = true
	_dave.talk("嘿 %s！这里是你的智慧树！我会给你一些肥料让你开始的。" % Global.game.player_manager.current_profile.display_name)


func _finish_intro() -> void:
	_dave.queue_free()
	_dave = null
	_refresh_feed_input()
	intro_closed.emit()


func _refresh_feed_input() -> void:
	var busy := is_instance_valid(_food_effect) or _growing or is_intro_active()
	interaction_button.visible = not busy
	_bank.button.disabled = busy or _food_count <= 0
	if _bank.button.disabled:
		_bank.set_selected(false)
	_refresh_feed_highlight()


func _set_tree_hovered(hovered: bool) -> void:
	_tree_hovered = hovered
	_refresh_feed_highlight()


func _refresh_feed_highlight() -> void:
	var holding_food := is_feed_selected()
	interaction_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if holding_food else Control.CURSOR_ARROW
	tree.set_feed_highlight(holding_food and _tree_hovered, _height)


func _update_tree_layout() -> void:
	# 点击区以树节点为原点，覆盖当前高度的树苗或树干。
	var bounds := Rect2(280, 155, 225, 305)
	var bubble_position := Vector2(390, 55)
	if _height <= 1:
		bounds = Rect2(310, 275, 175, 175)
	elif _height < 7:
		bounds = Rect2(290, 255, 205, 195)
	elif _height < 12:
		bounds = Rect2(290, 215, 205, 225)
		bubble_position = Vector2(395, 78)
	if _height < 7:
		bubble_position = Vector2(400, 165)
	interaction_button.position = bounds.position
	interaction_button.size = bounds.size
	# 气泡在 HUD 画布上，需要加上树在宽屏场景里的横向偏移。
	bubble_position.x += tree.position.x
	wisdom_bubble.position = bubble_position
