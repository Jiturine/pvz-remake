class_name StinkyGardenController extends RefCounted
## 温室蜗牛的寻币、睡醒和喂食流程。

const AWAKE_SECONDS := 180
const CHOCOLATE_SECONDS := 3600
const RETARGET_SECONDS := 1.0
const POSITION_SAVE_SECONDS := 5.0

var view: Stinky
var _garden: ZenGardenController
var _scene: GreenHouse
var _goal := Vector2.ZERO
var _bounds := Rect2()
var _sleep_y := 0.0
var _retarget_left := 0.0
var _save_left := POSITION_SAVE_SECONDS
var _ground_x := 0.0
var _sleep_hint_shown := false

func attach(scene: ZenGardenScene, garden: ZenGardenController) -> void:
	detach()
	if not scene is GreenHouse:
		return
	if not garden.profile.unlocks.has(&"stinky"):
		return
	_garden = garden
	_scene = scene as GreenHouse
	var data := _data()
	var previous_seen := data.stinky_seen
	var previous_awake := data.stinky_last_awake
	if not data.stinky_seen:
		data.stinky_seen = true
		data.stinky_last_awake = int(Time.get_unix_time_from_system())
		if not _save():
			data.stinky_seen = previous_seen
			data.stinky_last_awake = previous_awake
			_garden = null
			_scene = null
			return
	view = Global.entity_registry.create(&"stinky") as Stinky
	_scene.add_child(view)
	view.clicked.connect(_on_clicked)
	_bounds = _get_roaming_bounds()
	_sleep_y = _bounds.end.y
	var initial := data.stinky_position
	if initial.x < 0.0:
		initial = _pick_wander_goal()
	view.position = Vector2(clampf(initial.x, _bounds.position.x, _bounds.end.x),
		clampf(initial.y, _bounds.position.y, _bounds.end.y))
	_goal = view.position
	_retarget_left = 0.0
	_save_left = POSITION_SAVE_SECONDS
	_sleep_hint_shown = false
	if should_be_awake():
		view.set_animation_state(Stinky.AnimationState.Crawl, false)
	else:
		view.position.y = _sleep_y
		view.set_animation_state(Stinky.AnimationState.Sleep, false)
		view.show_sleeping(true)
	_ground_x = view.get_ground_x()
	_refresh_visual()

func detach() -> void:
	if is_instance_valid(view):
		_data().stinky_position = view.position
		_save()
		view.queue_free()
	view = null
	_scene = null
	_garden = null

func update(delta: float) -> void:
	if not is_instance_valid(view):
		return
	view.button.disabled = _garden.tutorial_talking
	_refresh_visual()
	_save_left -= delta
	if _save_left <= 0.0:
		_save_left = POSITION_SAVE_SECONDS
		if _data().stinky_position != view.position:
			_data().stinky_position = view.position
			_save()
	if _garden.tutorial_talking:
		return
	var state := view.animation_state
	if state == Stinky.AnimationState.Sleep:
		if should_be_awake():
			view.show_sleeping(false)
			view.set_animation_state(Stinky.AnimationState.Crawl)
		return
	if state in [Stinky.AnimationState.In, Stinky.AnimationState.Out, Stinky.AnimationState.Turn]:
		_ground_x = view.get_ground_x()
		return
	var boosted := has_chocolate()
	var held_chocolate := _garden.get_selected_tool() == &"chocolate" and not boosted
	if held_chocolate:
		if view.animation_state != Stinky.AnimationState.Idle:
			view.set_animation_state(Stinky.AnimationState.Idle)
		_ground_x = view.get_ground_x()
		return
	if view.animation_state == Stinky.AnimationState.Idle:
		view.set_animation_state(Stinky.AnimationState.Crawl)
	if not should_be_awake():
		_goal = Vector2(view.position.x, _sleep_y + 10.0)
		if view.position.y >= _sleep_y:
			if view.facing_right:
				view.set_facing_right(false)
				view.set_animation_state(Stinky.AnimationState.Turn)
			else:
				view.set_animation_state(Stinky.AnimationState.Sleep)
			return
	else:
		_collect_nearby_coins()
		_retarget_left -= delta
		if _retarget_left <= 0.0 or view.position.distance_to(_goal) < 5.0:
			_pick_goal()
			_retarget_left = RETARGET_SECONDS
			if view.animation_state == Stinky.AnimationState.Turn:
				return
	var ground := view.get_ground_x()
	var ground_delta := maxf(0.0, ground - _ground_x)
	_ground_x = ground
	var speed_x := ground_delta * 15.0
	if boosted:
		speed_x = maxf(speed_x, 50.0 * delta)
	view.position.x = move_toward(view.position.x, _goal.x, speed_x)
	var distance_y := absf(_goal.y - view.position.y)
	var vertical_factor := lerpf(0.2, 1.0, clampf((distance_y - 5.0) / 15.0, 0.0, 1.0))
	view.position.y = move_toward(view.position.y, _goal.y,
		(100.0 if boosted else 50.0) * vertical_factor * delta)
	view.z_index = clampi(floori(view.position.y - 30.0), -4000, 4000)

func has_chocolate(now: int = -1) -> bool:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	return _within(now, _data().stinky_last_chocolate, CHOCOLATE_SECONDS)

func should_be_awake(now: int = -1) -> bool:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	return has_chocolate(now) or _within(now, _data().stinky_last_awake, AWAKE_SECONDS)

func wake() -> bool:
	var data := _data()
	var previous := data.stinky_last_awake
	var previous_woken := data.stinky_woken
	data.stinky_last_awake = int(Time.get_unix_time_from_system())
	data.stinky_woken = true
	if not _save():
		data.stinky_last_awake = previous
		data.stinky_woken = previous_woken
		return false
	if is_instance_valid(view):
		view.show_sleeping(false)
		if view.animation_state == Stinky.AnimationState.Sleep:
			view.set_animation_state(Stinky.AnimationState.Crawl)
	Global.audio_manager.play_sfx(&"tap")
	return true

func feed_chocolate() -> bool:
	var profile := _garden.profile
	var amount := int(profile.zen_garden.consumables.get(&"chocolate", 0))
	if amount <= 0 or has_chocolate():
		return false
	var data := _data()
	var previous_awake := data.stinky_last_awake
	var previous_chocolate := data.stinky_last_chocolate
	var previous_woken := data.stinky_woken
	var now := int(Time.get_unix_time_from_system())
	data.stinky_last_awake = now
	data.stinky_last_chocolate = now
	data.stinky_woken = true
	profile.zen_garden.consumables[&"chocolate"] = amount - 1
	if not _save():
		data.stinky_last_awake = previous_awake
		data.stinky_last_chocolate = previous_chocolate
		data.stinky_woken = previous_woken
		profile.zen_garden.consumables[&"chocolate"] = amount
		return false
	if is_instance_valid(view):
		view.show_sleeping(false)
		if view.animation_state == Stinky.AnimationState.Sleep:
			view.set_animation_state(Stinky.AnimationState.Crawl)
		_garden.show_chocolate_effect(view.global_position + Vector2(0, -20))
	Global.audio_manager.play_sfx(&"mindcontrolled")
	Global.audio_manager.play_sfx(&"tap")
	_garden.clear_selected_tool()
	_garden.refresh_tool_banks()
	return true

func _on_clicked() -> void:
	if _garden.tutorial_talking:
		return
	match _garden.get_selected_tool():
		&"": wake()
		&"chocolate": feed_chocolate()

func _refresh_visual() -> void:
	if view.animation_state == Stinky.AnimationState.Sleep and not _data().stinky_woken and not _sleep_hint_shown:
		_sleep_hint_shown = true
		_garden.show_hint("臭臭蜗牛睡着了！点击叫醒它！")
	view.show_sleeping(view.animation_state == Stinky.AnimationState.Sleep)
	view.set_chocolate_visual(has_chocolate())

func _pick_goal() -> void:
	var best_weight := INF
	var best_coin: CurrencyCollectible
	for coin in _coins():
		var movement := Component.require_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent
		if not movement.touch_ground:
			continue
		var point := _coin_point(coin)
		var weight := view.position.distance_to(point)
		if coin.entity_id == &"coin_gold":
			weight -= 40.0
		elif coin.entity_id == &"diamond":
			weight -= 80.0
		if point.distance_to(_goal) < 5.0:
			weight -= 20.0 + 40.0 * clampf((60.0 - movement.ground_lifetime - 30.0) / 30.0, 0.0, 1.0)
		if weight < best_weight:
			best_weight = weight
			best_coin = coin
	if best_coin != null:
		_goal = _coin_point(best_coin)
	elif view.position.distance_to(_goal) <= 10.0:
		_goal = _pick_wander_goal()
	var right := _goal.x > view.position.x
	if absf(_goal.x - view.position.x) > 1.0 and right != view.facing_right:
		view.set_facing_right(right)
		view.set_animation_state(Stinky.AnimationState.Turn)
		_ground_x = view.get_ground_x()

func _collect_nearby_coins() -> void:
	for coin in _coins():
		if view.position.distance_to(_coin_point(coin)) < 20.0:
			coin.collect()

func _coins() -> Array[CurrencyCollectible]:
	var result: Array[CurrencyCollectible] = []
	for child in _scene.get_children():
		if child is CurrencyCollectible and not child.is_collected and not child.is_queued_for_deletion():
			result.append(child)
	return result

func _coin_point(coin: CurrencyCollectible) -> Vector2:
	return _scene.to_local(coin.global_position) + Vector2(0, 30)

func _pick_wander_goal() -> Vector2:
	var slots := _scene.slots.get_children()
	var total := 0.0
	var weights: Array[float] = []
	for slot: GardenSlot in slots:
		var point := _scene.to_local(slot.global_position) + Vector2(0, 50)
		var weight := maxf(1.0, 2000.0 - absf(point.y - (view.position.y if is_instance_valid(view) else point.y))) if slot.plant != null else 1.0
		weights.append(weight)
		total += weight
	var choice := randf() * total
	for index in slots.size():
		choice -= weights[index]
		if choice <= 0.0:
			return _scene.to_local(slots[index].global_position) + Vector2(0, 50)
	return _bounds.get_center()

func _get_roaming_bounds() -> Rect2:
	var bounds := Rect2(_scene.to_local(_scene.slots.get_child(0).global_position) + Vector2(0, 50), Vector2.ZERO)
	for slot: GardenSlot in _scene.slots.get_children():
		bounds = bounds.expand(_scene.to_local(slot.global_position) + Vector2(0, 50))
	return bounds

func _data() -> ZenGardenData:
	return _garden.profile.zen_garden

func _save() -> bool:
	var success := Global.game.player_manager.save_current_profile() == OK
	if not success:
		push_error("蜗牛状态保存失败。")
	return success

static func _within(now: int, timestamp: int, duration: int) -> bool:
	return timestamp > 0 and now >= timestamp and now - timestamp < duration
