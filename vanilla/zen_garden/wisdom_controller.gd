class_name WisdomController extends RefCounted
## 智慧树养护控制器

var _wisdom_text: Dictionary = TextSerializer.load_file("res://vanilla/zen_garden/wisdom_text.yaml")

var _view: WeakRef
var _feeding := false
var _repeat_hint := false

func attach(view: TreeOfWisdomScene) -> void:
	_view = weakref(view)
	_feeding = false
	_repeat_hint = false
	view.tree_clicked.connect(_on_tree_clicked)
	view.growth_finished.connect(_finish_growth)
	view.wisdom_timer.timeout.connect(_advance_wisdom.bind(view))
	view.tree_exiting.connect(_detach.bind(view), CONNECT_ONE_SHOT)
	var profile := Global.game.player_manager.current_profile
	view.show_height(profile.tree_height, false)
	view.refresh_stock(int(profile.zen_garden.consumables.get(&"tree_food", 0)))
	if not profile.completed_tutorials.get(&"tree_of_wisdom_intro", false):
		view.intro_acknowledged.connect(_complete_intro.bind(view), CONNECT_ONE_SHOT)
		view.intro_closed.connect(_start_idle_wait.bind(view), CONNECT_ONE_SHOT)
		view.show_intro()
	else:
		_start_idle_wait(view)


func _complete_intro(view: TreeOfWisdomScene) -> void:
	var profiles := Global.game.player_manager
	var profile := profiles.current_profile
	if profile.completed_tutorials.get(&"tree_of_wisdom_intro", false):
		return
	var previous_stock := profile.zen_garden.consumables.duplicate()
	# 首次确认入场对白时赠送五份树肥，完成标记与库存一起保存。
	profile.zen_garden.consumables[&"tree_food"] = profile.zen_garden.consumables.get(&"tree_food", 0) + 5
	profile.completed_tutorials[&"tree_of_wisdom_intro"] = true
	if profiles.save_current_profile() != OK:
		profile.zen_garden.consumables = previous_stock
		profile.completed_tutorials.erase(&"tree_of_wisdom_intro")
		push_error("智慧树入场教学保存失败，已回退。")
	view.refresh_stock(int(profile.zen_garden.consumables.get(&"tree_food", 0)))

func feed() -> void:
	var view = _view.get_ref() if _view != null else null
	if view == null or _feeding or view.is_intro_active():
		return
	var profile := Global.game.player_manager.current_profile
	var stock: int = int(profile.zen_garden.consumables.get(&"tree_food", 0))
	if stock <= 0 or not profile.unlocks.has(&"wisdom_tree"):
		return
	var effect := Global.entity_registry.create(&"tree_food") as TreeFood
	if effect == null:
		return
	# 高度和扣费一起提交，保存失败不能消耗肥料或开始成长。
	profile.zen_garden.consumables[&"tree_food"] = maxi(0, stock - 1)
	profile.tree_height += 1
	if Global.game.player_manager.save_current_profile() != OK:
		effect.free()
		profile.tree_height -= 1
		profile.zen_garden.consumables[&"tree_food"] = maxi(0, stock)
		push_error("智慧树养护保存失败，已回退。")
		return
	if profile.tree_height >= 100:
		Global.game.achievement_manager.unlock(&"vanilla:towering_wisdom")
	_feeding = true
	_repeat_hint = false
	view.refresh_stock(stock - 1)
	effect.fertilize.connect(_start_growth.bind(view, profile.tree_height), CONNECT_ONE_SHOT)
	view.play_tree_food(effect)
	Global.audio_manager.play_sfx(&"fertilizer")


func _start_growth(view: TreeOfWisdomScene, height: int) -> void:
	view.show_height(height, true)
	Global.audio_manager.play_sfx(&"plantgrow")

func _finish_growth() -> void:
	_feeding = false
	var view = _view.get_ref() if _view != null else null
	if view != null:
		var height := Global.game.player_manager.current_profile.tree_height
		var index := clampi(height - 1, 1, 49)
		if height == 100:
			index = 800
		elif height == 500:
			index = 900
		elif height == 1000:
			index = 1000
		elif height > 1000:
			index = 1100
		if height > 1:
			_show_line(view, index, 10.0)
		else:
			_start_idle_wait(view)


func _start_idle_wait(view: TreeOfWisdomScene) -> void:
	view.wisdom_timer.start(randf_range(7.0, 15.0))


func _advance_wisdom(view: TreeOfWisdomScene) -> void:
	var height := Global.game.player_manager.current_profile.tree_height
	if _repeat_hint:
		_repeat_hint = false
		var index := randi_range(2, clampi(height, 3, 49))
		for milestone in [100, 500, 1000]:
			if height >= milestone and randi_range(1, 47) == 1:
				index = {100: 800, 500: 900, 1000: 1000}[milestone]
				break
		_show_line(view, index, 6.0)
	elif view.wisdom_bubble.visible:
		view.show_wisdom("")
		view.wisdom_timer.start(randf_range(7.0, 10.0))
	else:
		var roll := randi_range(0, 2)
		var index := 600
		if height >= 5 and roll == 0:
			index = 500
			_repeat_hint = true
		elif height > 1 and roll == 1:
			index = randi_range(101, 110)
		elif height > 1:
			var first := 201 if height < 12 else (301 if height < 50 else 401)
			index = first + randi_range(0, 3)
		_show_line(view, index, 4.0)


func _show_line(view: TreeOfWisdomScene, index: int, duration: float) -> void:
	var line: String = _wisdom_text.get("TREE_OF_WISDOM_%d" % index, "")
	if line.is_empty():
		_start_idle_wait(view)
	else:
		view.show_wisdom(line, duration)

func _detach(view: TreeOfWisdomScene) -> void:
	if _view == null or _view.get_ref() != view:
		return
	view.tree_clicked.disconnect(_on_tree_clicked)
	view.growth_finished.disconnect(_finish_growth)
	_feeding = false
	_view = null

func _on_tree_clicked() -> void:
	var view = _view.get_ref()
	if view.is_feed_selected():
		feed()
