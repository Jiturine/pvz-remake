class_name Store extends Node2D
## 商店场景的界面

signal close_requested

const ITEM_VIEW_SCENE := preload("res://vanilla/scenes/store/store_item_view.tscn")
const PAGE_SWITCH_DURATION := 0.5
const AMBIENT_DIALOGUE: Array = [
	"启动所有已标价的花哨小玩意！！",
	{"text": "一起来吧！我疯——掉啦！！", "style": CrazyDave.TalkStyle.Small, "voice": &"dave_scream"},
	"我们的价格贵的难以置信！！！",
	"我吃地上的东西。",
]

## 场景主背景
@export var background: Sprite2D

## 夜晚版本的背景图
@export var background_night_texture: Texture2D

@export var car_open: Sprite2D
@export var car_night_overlay: Sprite2D
@export var car_closed: Sprite2D
@export var car_closed_night_overlay: Sprite2D

## 后备箱盖
@export var hatchback: Sprite2D

## 顶部标牌
@export var store_sign: Sprite2D
@export var store_sign_animation_player: AnimationPlayer

## 下一页按钮
@export var next_button: TextureButton

## 上一页按钮
@export var prev_button: TextureButton

## 主菜单按钮
@export var back_button: BaseButton

## 8个槽位
@export var slot_markers: Array[Marker2D]

@export var page_label: Label

## 钱币栏左上角的屏幕位置；面板由 UIManager 创建。
@export var coin_bank_position := Vector2(901, 535)

@export var dave_position: Marker2D

## 原版商店气泡相对戴夫向左180、向上78，使用向下指向戴夫的背景。
@export var dave_bubble_position := Vector2(105, -58)
@export var dave_bubble_texture: Texture2D

var crazy_dave: CrazyDave

var _logic: StoreLogic
var _coin_bank: CoinBank
var _visible_pages: Array[int] = []
var _page_index := 0
# 入口通过商品定位，页号由目录顺序计算，仍受解锁条件约束。
var _focus_item: StringName
var _switching_page := false
var _waiting_dialog := false
var _night := false
var _return_scene: StringName = &"start_menu"
var _return_level: StringName
var _intro_dialogue: Array = []
var _intro_dialogue_index := -1
var _intro_active := false
var _intro_reward := 0
var _garden_intro := false
var _return_label := ""
var _embedded := false
var _intro_hatch_timer: Timer
var _intro_hatch_line := -1
var _hovered_item: StringName
var _message_item: StringName
var _bubble_time_left := 0.0
var _ambient_time_left := 2.0
var _previous_ambient_index := -1

# 后备箱震动按秒计时，每帧只设置一次可见偏移。
var _hatch_shake_time_left := 0.0
var _hatch_shake_y := 0


## 在换入场景前设置昼夜外观和返回目标。
func setup(data: Dictionary) -> void:
	_night = bool(data.get("night", false))
	_focus_item = StringName(data.get("focus_item", &""))
	_return_scene = StringName(data.get("return_scene", &"start_menu"))
	_return_level = StringName(data.get("return_level", &""))
	_intro_dialogue.assign(data.get("intro_dialogue", []))
	_intro_hatch_line = int(data.get("intro_hatch_line", -1))
	_intro_reward = int(data.get("intro_reward", 0))
	_garden_intro = bool(data.get("garden_intro", false))
	_return_label = str(data.get("return_label", ""))
	_embedded = bool(data.get("embedded", false))


func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"buttonclick")
	crazy_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	dave_position.add_child(crazy_dave)
	crazy_dave.speech_bubble.position = dave_bubble_position
	if dave_bubble_texture != null:
		crazy_dave.speech_bubble.background.texture = dave_bubble_texture
	_logic = StoreLogic.new(Global.game.player_manager, Global.game.store_manager)
	# 购买、指令解锁及切换档案都按当前权益刷新商品状态。
	Global.game.player_manager.profile_changed.connect(_refresh)
	_logic.store_manager.changed.connect(_refresh)
	_coin_bank = Global.ui_manager.open_panel(&"coin_bank", {
		"persistent": true,
		"amount": _logic.get_balance(),
	}) as CoinBank
	_coin_bank.offset = coin_bank_position - (_coin_bank.body as Control).position
	_apply_theme()
	_set_hatch_open(not _garden_intro and _intro_hatch_line < 0)
	if not _return_label.is_empty():
		var label := back_button.find_child("BackButton", true, false) as Label
		if label != null:
			label.text = _return_label
	_visible_pages = _logic.get_visible_pages()
	var focused_page := _logic.store_manager.get_item_page(_focus_item)
	if focused_page in _visible_pages:
		_page_index = _visible_pages.find(focused_page)
	_refresh()
	_store_sign_enter()
	if crazy_dave:
		crazy_dave.enter()
		if not _intro_dialogue.is_empty():
			_begin_intro_dialogue()


func _process(delta: float) -> void:
	if _hatch_shake_time_left > 0.0:
		_hatch_shake_time_left = maxf(0.0, _hatch_shake_time_left - delta)
		_set_hatch_shake(randi_range(1, 3) if _hatch_shake_time_left > 0.35 else 0)
	_update_speech(delta)


func _update_speech(delta: float) -> void:
	if _waiting_dialog or _switching_page or crazy_dave.animation_state in [
			CrazyDave.AnimationState.Off, CrazyDave.AnimationState.Enter,
			CrazyDave.AnimationState.EnterHanding, CrazyDave.AnimationState.EnterUp]:
		return
	if not _hovered_item.is_empty():
		_show_item_description(_hovered_item)
		return
	if _bubble_time_left > 0.0:
		_bubble_time_left = maxf(0.0, _bubble_time_left - delta)
		if _bubble_time_left == 0.0:
			crazy_dave.clear_message()
			crazy_dave.idle()
			_message_item = &""
		return
	_ambient_time_left -= delta
	if _ambient_time_left <= 0.0:
		_show_ambient_dialogue()


func _show_ambient_dialogue() -> void:
	var profile := Global.game.player_manager.current_profile
	var weights: Array[int] = [100, 100, 100, 20 if profile.finished_adventure_count > 0 else 0]
	if _previous_ambient_index >= 0:
		weights[_previous_ambient_index] = 0
	var total_weight := 0
	for weight in weights:
		total_weight += weight
	var pick := randi_range(1, total_weight)
	for index in weights.size():
		pick -= weights[index]
		if pick <= 0:
			_previous_ambient_index = index
			_message_item = &""
			_talk_dialogue(AMBIENT_DIALOGUE[index])
			_bubble_time_left = 8.0
			_ambient_time_left = randf_range(5.0, 10.0)
			return


func _start_hatch_shake(duration: float) -> void:
	_set_hatch_shake(0)
	_hatch_shake_time_left = duration


func _set_hatch_shake(offset_y: int) -> void:
	var movement := Vector2(0, offset_y - _hatch_shake_y)
	for node in [car_open, car_closed, hatchback, car_night_overlay, car_closed_night_overlay,
			back_button, prev_button, next_button]:
		node.position += movement
	_hatch_shake_y = offset_y


func _input(event: InputEvent) -> void:
	if _intro_active and _is_dialogue_advance(event):
		_advance_intro_dialogue()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") and not _waiting_dialog:
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _begin_intro_dialogue() -> void:
	_waiting_dialog = true
	_set_buttons_enabled(false)
	await crazy_dave.entered
	if not is_instance_valid(crazy_dave):
		return
	_intro_dialogue_index = 0
	_intro_active = true
	_show_intro_line()


func _advance_intro_dialogue() -> void:
	_intro_dialogue_index += 1
	# 戴夫确认拿到玉米卷时支付 $1000，档案与显示金额一致。
	if _intro_dialogue_index == 2 and _intro_reward > 0:
		var profile := Global.game.player_manager.current_profile
		profile.coins += _intro_reward
		Global.game.player_manager.save_current_profile()
		Global.audio_manager.play_sfx(&"diamond")
		_refresh()
	if _intro_dialogue_index < _intro_dialogue.size():
		_show_intro_line()
		return
	# 开箱位置等于台词数量时，在最后一句被点击后才打开。
	if _intro_dialogue_index == _intro_hatch_line:
		_open_intro_hatch()
	crazy_dave.clear_message()
	crazy_dave.idle()
	_intro_active = false
	_bubble_time_left = 5.0
	if _intro_hatch_timer != null and not _intro_hatch_timer.is_stopped():
		return
	_waiting_dialog = false
	_set_buttons_enabled(true)


## 每句可直接使用字符串，或指定文字、动作、语音及手持贴图。
func _show_intro_line() -> void:
	var line := _dialogue_data(_intro_dialogue[_intro_dialogue_index])
	var handing_texture := line.get("handing_texture") as Texture2D
	crazy_dave.set_handing_visual(null)
	if handing_texture != null:
		var bag := Sprite2D.new()
		bag.texture = handing_texture
		bag.centered = false
		crazy_dave.set_handing_visual(bag, line.get("handing_offset", Vector2.ZERO), Vector2.ONE)
	if _intro_dialogue_index == _intro_hatch_line:
		_open_intro_hatch()
	_talk_dialogue(line)

func _open_intro_hatch() -> void:
	_set_hatch_open(true)
	Global.audio_manager.play_sfx(&"hatchback_open")
	# 原版打开后备箱后等待150cs；快速点完台词也不能提前操作按钮。
	if _intro_hatch_timer == null:
		_intro_hatch_timer = Timer.new()
		_intro_hatch_timer.one_shot = true
		add_child(_intro_hatch_timer)
		_intro_hatch_timer.timeout.connect(func() -> void:
			if not _intro_active:
				_waiting_dialog = false
				_set_buttons_enabled(true))
	_intro_hatch_timer.start(1.5)
	_start_hatch_shake(1.5)


func _dialogue_data(line: Variant) -> Dictionary:
	return line if line is Dictionary else {"text": str(line)}


func _talk_dialogue(line: Variant) -> void:
	var data := _dialogue_data(line)
	crazy_dave.talk(data["text"], data.get("style", CrazyDave.TalkStyle.Auto),
		data.get("handing_texture") != null, data.get("voice", &""), data.get("play_sound", true))


func _is_dialogue_advance(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	return event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_SPACE, KEY_ENTER]


func _refresh() -> void:
	_coin_bank.show_amount(_logic.get_balance())
	_visible_pages = _logic.get_visible_pages()
	_page_index = clampi(_page_index, 0, maxi(0, _visible_pages.size() - 1))
	var page_count := _visible_pages.size()
	page_label.text = "第%d页，共 %d 页" % [0 if page_count == 0 else _page_index + 1, page_count]
	prev_button.visible = page_count > 1
	next_button.visible = page_count > 1
	_rebuild_items()


func _rebuild_items() -> void:
	_hovered_item = &""
	_message_item = &""
	for marker in slot_markers:
		for child in marker.get_children():
			if child is StoreItemView:
				marker.remove_child(child)
				child.queue_free()
	if _visible_pages.is_empty():
		return
	var page := _visible_pages[_page_index]
	var items := _logic.store_manager.get_page_items(page)
	for index in items.size():
		var item := items[index]
		if not _logic.is_visible(item):
			continue
		var view := ITEM_VIEW_SCENE.instantiate() as StoreItemView
		slot_markers[index].add_child(view)
		view.setup(item, _logic.get_cost(item), _logic.is_available(item), _logic.is_sold_out(item))
		view.pressed.connect(_on_item_pressed)
		view.hovered.connect(_on_item_hovered)
		view.unhovered.connect(_on_item_unhovered)


func _on_item_hovered(item_id: StringName) -> void:
	_hovered_item = item_id


func _on_item_unhovered(item_id: StringName) -> void:
	if _hovered_item == item_id:
		_hovered_item = &""


func _show_item_description(item_id: StringName) -> void:
	var item := _logic.store_manager.get_item(item_id)
	if not _logic.is_visible(item):
		return
	_bubble_time_left = 1.0
	if _message_item != item_id:
		_message_item = item_id
		var description := item.description
		if item.id == &"packet_upgrade":
			description = description % clampi(7 + _logic.get_owned_count(item.id), 7, 10)
		crazy_dave.talk(description, CrazyDave.TalkStyle.Auto, false, &"", false)


func _on_item_pressed(item_id: StringName) -> void:
	if _waiting_dialog or _switching_page:
		return
	var item := _logic.store_manager.get_item(item_id)
	if not _logic.is_available(item) or _logic.is_sold_out(item):
		return
	if _logic.get_balance() < _logic.get_cost(item):
		_show_message("金币不足", "你现在还无法购买这一物品。打倒更多僵尸，挣更多的钱吧！")
		return
	_show_purchase_confirmation(item)


func _show_purchase_confirmation(item: StoreManager.Item) -> void:
	_waiting_dialog = true
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": "买下这个物品？",
		"content": "你真的要买下这个物品吗",
		"button_count": 2,
		"button_text": ["是", "否"],
	}) as Dialog
	if dialog == null:
		_waiting_dialog = false
		return
	dialog.left_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		_waiting_dialog = false
		_handle_purchase_result(item, _logic.purchase(item.id))
	, CONNECT_ONE_SHOT)
	dialog.right_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		_waiting_dialog = false
	, CONNECT_ONE_SHOT)


func _handle_purchase_result(item: StoreManager.Item, result: StoreLogic.PurchaseResult) -> void:
	match result:
		StoreLogic.PurchaseResult.Success:
			if item.id == &"packet_upgrade":
				_show_message("更多卡片槽！", "现在你可以在每个关卡选择%d植物种子了！" % (6 + _logic.get_owned_count(item.id)))
			elif item.id == &"tree_of_wisdom":
				_offer_visit_tree()
		StoreLogic.PurchaseResult.NotEnoughMoney:
			_show_message("金币不足", "你现在还无法购买这一物品。打倒更多僵尸，挣更多的钱吧！")
		StoreLogic.PurchaseResult.SaveFailed:
			push_error("商店购买保存失败，交易已回退：%s" % item.id)
		_:
			_refresh()


## 购买已经提交，是否立即前往由玩家决定；拒绝不撤销购买。
func _offer_visit_tree() -> void:
	_waiting_dialog = true
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": "拜访智慧树？",
		"content": "你想现在拜访智慧树吗？",
		"button_count": 2,
		"button_text": ["是", "否"],
	}) as Dialog
	if dialog == null:
		_waiting_dialog = false
		return
	dialog.left_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		_waiting_dialog = false
		Global.scene_manager.change_scene(&"vanilla:tree_of_wisdom")
	, CONNECT_ONE_SHOT)
	dialog.right_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		_waiting_dialog = false
	, CONNECT_ONE_SHOT)


func _show_message(title: String, content: String) -> void:
	_waiting_dialog = true
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": title,
		"content": content,
		"button_count": 1,
		"button_text": "确定",
	}) as Dialog
	if dialog == null:
		_waiting_dialog = false
		return
	dialog.single_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		_waiting_dialog = false
	, CONNECT_ONE_SHOT)


func _on_next_pressed() -> void:
	_switch_page(1)


func _on_prev_pressed() -> void:
	_switch_page(-1)


func _switch_page(direction: int) -> void:
	if _switching_page or _visible_pages.size() <= 1:
		return
	_switching_page = true
	_set_buttons_enabled(false)
	_set_hatch_open(false)
	_start_hatch_shake(0.5)
	Global.audio_manager.play_sfx(&"hatchback_close")
	crazy_dave.clear_message()
	crazy_dave.idle()
	_message_item = &""
	_bubble_time_left = 0.0
	await get_tree().create_timer(PAGE_SWITCH_DURATION).timeout
	_hatch_shake_time_left = 0
	_set_hatch_shake(0)
	_page_index = wrapi(_page_index + direction, 0, _visible_pages.size()) if not _visible_pages.is_empty() else 0
	_refresh()
	_set_hatch_open(true)
	_set_buttons_enabled(true)
	_switching_page = false


func _set_hatch_open(open: bool) -> void:
	# 本项目昼夜车身均为整车贴图，互斥显示；关闭箱盖叠在对应车身上。
	car_open.visible = not _night
	car_night_overlay.visible = _night
	hatchback.visible = open
	car_closed.visible = not open
	car_closed_night_overlay.visible = _night and not open
	for marker in slot_markers:
		marker.visible = open


func _exit_tree() -> void:
	if is_instance_valid(_coin_bank):
		Global.ui_manager.close_panel_instance(_coin_bank)


func _set_buttons_enabled(value: bool) -> void:
	back_button.disabled = not value
	prev_button.disabled = not value
	next_button.disabled = not value


func _store_sign_enter() -> void:
	store_sign_animation_player.play("Enter")


func _apply_theme() -> void:
	car_night_overlay.visible = _night
	if not _night:
		return
	background.texture = background_night_texture


func _on_back_pressed() -> void:
	if _switching_page or _waiting_dialog:
		return
	close_requested.emit()
	if _embedded:
		queue_free()
		return
	if not _return_level.is_empty() and Global.game.level_manager.has_level(_return_level):
		Global.game.level_manager.enter_level(_return_level)
		return
	Global.scene_manager.change_scene(_return_scene)
