class_name ZenGardenController extends RefCounted
## 禅境花园管理器

var _tutorial_text: Dictionary = TextSerializer.load_file("res://vanilla/zen_garden/tutorial_text.yaml")

## 智慧树使用独立养护流程，和普通盆栽共享花园入口。
var wisdom := WisdomController.new()
var stinky := StinkyGardenController.new()

var scene: ZenGardenScene:
	get:
		return Global.get_scene_root() as ZenGardenScene

var tool_banks: Array[ZenToolBank] = []

var back_button: TextureButton

var store_button: TextureButton

var _panels: Array[Node] = []
var _menu_panel: GameMenuButton
var _shop_panel: ZenGardenShopButton
var _garden_switch: GardenSwitch
var _garden_scene_id: StringName
var _switching_garden := false

var _tutorial_arrow: TextureRect

var _tutorial_flash: Tween

var _need_refresh_left := 0.0

## 当前玩家长期档案。
var profile: PlayerProfile:
	get:
		return Global.game.player_manager.current_profile

# 当前拿起的工具架。
var _selected_bank: ZenToolBank
var _glove_record: ZenGardenData.PlantRecord
var _sale_pending := false
var _sale_dialog: Dialog

## 当前合法落点的盆栽预览。
var _placement_preview: GardenSlot

## 教学流程阶段
enum TutorialState {
	Off,
	Intro,
	PickupWater,
	WaterPlant,
	KeepWatering,
	VisitStore,
	FertilizePlants,
	Completed,
}

var tutorial_state := TutorialState.Off
var tutorial_talking: bool:
	get:
		return tutorial_state == TutorialState.Intro


## 切换工具选择，始终保证只有一个鼠标预览。
func select_tool(bank: ZenToolBank) -> void:
	if tutorial_talking or _sale_pending:
		return
	if bank.button.disabled or not bank.visible:
		return
	if bank.tool_id in [&"fertilizer", &"bug_spray", &"chocolate"] and int(profile.zen_garden.consumables.get(bank.tool_id, 0)) <= 0:
		Global.audio_manager.play_sfx(&"buzzer")
		return
	Global.audio_manager.play_sfx(&"tap2")
	_cancel_glove()
	var deselect := _selected_bank == bank
	if _selected_bank != null:
		_selected_bank.set_selected(false)
	_selected_bank = null if deselect else bank
	if _selected_bank:
		_selected_bank.set_selected(true)
		if tutorial_state == TutorialState.PickupWater and bank.tool_id == &"watering_can":
			_set_tutorial_state(TutorialState.WaterPlant)


## 在植物挂点具使用工具
func use_on(plant: Plant, point := Vector2.INF) -> void:
	if _selected_bank == null or _sale_pending:
		return
	var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent if plant != null else null
	var tool := _selected_bank.tool_id
	if garden_comp == null and tool in [&"money_sign", &"glove"] and _glove_record == null:
		Global.audio_manager.play_sfx(&"tap2")
		clear_selected_tool()
		return
	if tool == &"money_sign":
		_request_sale(garden_comp)
		return
	if tool == &"glove":
		_use_glove(garden_comp, point)
		return
	if tool == &"chocolate":
		_feed_plant_chocolate(garden_comp)
		return
	if garden_comp != null or tool == &"wheel_barrow":
		_selected_bank.set_selected(false)
		_selected_bank = null
	if tool == &"wheel_barrow":
		if (get_carried_plant() == null):
			if garden_comp == null:
				Global.audio_manager.play_sfx(&"tap2")
			move_to_wheelbarrow(garden_comp)
		else:
			place_from_wheelbarrow(scene.get_slot_at(point))
		return
	var area: bool = tool == &"watering_can" and profile.unlocks.has(&"gold_watering_can")
	if point == Vector2.INF and garden_comp != null:
		point = (garden_comp.get_parent() as Plant).global_position
	if area:
		var targets := _area_water_targets(point)
		if targets.is_empty():
			return
		garden_comp = targets[0]
	if garden_comp == null:
		Global.audio_manager.play_sfx(&"tap2")
		clear_selected_tool()
		return
	var need := garden_comp.get_need()
	var needs := {&"watering_can": ZenGardenData.Need.Water, &"fertilizer": ZenGardenData.Need.Fertilizer, &"bug_spray": ZenGardenData.Need.BugSpray, &"phonograph": ZenGardenData.Need.Music}
	if not needs.has(tool) or need != needs[tool]:
		return
	if tool in [&"fertilizer", &"bug_spray"] and int(profile.zen_garden.consumables.get(tool, 0)) <= 0:
		return
	if tool in [&"fertilizer", &"bug_spray"]:
		var stock := int(profile.zen_garden.consumables.get(tool, 0))
		profile.zen_garden.consumables[tool] = maxi(0, stock - 1)
		if Global.game.player_manager.save_current_profile() != OK:
			profile.zen_garden.consumables[tool] = maxi(0, stock)
			push_error("花园工具库存保存失败，已取消使用。")
			return
		refresh_tool_banks()
	var effect := Global.entity_registry.create(tool)
	scene.add_child(effect)
	# 原版工具动画以植物左上角为原点，本项目植物原点位于脚底中心。
	var tool_offsets := {
		&"watering_can": Vector2(-8, -80),
		&"fertilizer": Vector2(-40, -80),
		&"bug_spray": Vector2(14, -80),
		&"phonograph": Vector2(-20, -46),
	}
	effect.global_position = (garden_comp.get_parent() as Plant).global_position + tool_offsets[tool]
	if area:
		effect.global_position = point
	effect.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	if _selected_bank != null:
		_selected_bank.set_selected(false)
		_selected_bank = null
	var signals := {&"watering_can": &"water_trigger", &"fertilizer": &"fertilize", &"bug_spray": &"spray", &"phonograph": &"play"}
	var signal_name: StringName = signals[tool]
	effect.connect(signal_name, _apply_area_water.bind(point) if area else _apply_tool.bind(garden_comp, tool), CONNECT_ONE_SHOT)
	if effect is WateringCan:
		effect.start_use(area)
	else:
		effect.start_use()
	var sound: StringName = {&"watering_can": &"watering", &"fertilizer": &"fertilizer", &"bug_spray": &"bugspray", &"phonograph": &"phonograph"}[tool]
	Global.audio_manager.play_sfx(sound)


## 原版按植物中心与鼠标附近160×160矩形判断，左上包含、右下不包含。
func _area_water_targets(point: Vector2) -> Array[GardenComponent]:
	var result: Array[GardenComponent] = []
	var rect := Rect2(point + Vector2(-70, -80), Vector2(160, 160))
	for plant in scene.get_plants():
		var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
		# 原版比较mX+40、mY+40；本项目植物原点在脚底，中心需要上移40px。
		if rect.has_point(plant.global_position + Vector2(0, -40)) and garden_comp.get_need() == ZenGardenData.Need.Water:
			result.append(garden_comp)
	return result


## 范围浇水只在动画事件处批量提交，一次保存失败回退所有命中盆栽。
func _apply_area_water(point: Vector2) -> void:
	var applied: Array[Dictionary] = []
	for garden_comp in _area_water_targets(point):
		var previous := garden_comp.record.save()
		if garden_comp.apply_tool(&"watering_can"):
			if tutorial_state in [TutorialState.WaterPlant, TutorialState.KeepWatering]:
				garden_comp.record.last_watered_time = int(Time.get_unix_time_from_system()) - 9
			applied.append({"garden": garden_comp, "previous": previous})
	if applied.is_empty():
		return
	if Global.game.player_manager.save_current_profile() != OK:
		for entry in applied:
			entry.garden.record.restore(entry.previous)
		push_error("范围浇水保存失败，已回退所有盆栽。")
		return
	for entry in applied:
		_spawn_care_reward(entry.garden, &"watering_can")
		scene.refresh_plant_visual(entry.garden)
	if tutorial_state == TutorialState.WaterPlant:
		_set_tutorial_state(TutorialState.KeepWatering)
	update_tutorial()


# 一次使用只提交一次；写盘失败回滚记录与库存。
func _apply_tool(garden_comp: GardenComponent, tool: StringName) -> void:
	if scene == null or not is_instance_valid(garden_comp) or not scene.slots.is_ancestor_of(garden_comp):
		return
	var previous := garden_comp.record.save()
	var stock: int = int(profile.zen_garden.consumables.get(tool, 0))
	if not garden_comp.apply_tool(tool):
		return
	if tutorial_state in [TutorialState.WaterPlant, TutorialState.KeepWatering] and tool == &"watering_can":
		garden_comp.record.last_watered_time = int(Time.get_unix_time_from_system()) - 9
	# 原版教学施肥库存耗尽而仍有幼苗时，再赠五份，和养护一起提交。
	var refilled := tutorial_state == TutorialState.FertilizePlants and tool == &"fertilizer" and int(profile.zen_garden.consumables.get(tool, 0)) == 0 and not _all_tutorial_plants_grown()
	if refilled:
		profile.zen_garden.consumables[tool] = maxi(0, 5)
	if Global.game.player_manager.save_current_profile() != OK:
		garden_comp.record.restore(previous)
		if refilled:
			profile.zen_garden.consumables[tool] = maxi(0, stock)
		push_error("花园养护保存失败，已回退本次效果。")
		return
	if tutorial_state == TutorialState.WaterPlant and tool == &"watering_can":
		_set_tutorial_state(TutorialState.KeepWatering)
	if refilled:
		show_tutorial_step(_tutorial_text.ADVICE_ZEN_GARDEN_NEED_MORE_FERTILIZER, true, false, false, true, true)
	if tool in [&"bug_spray", &"phonograph"]:
		Global.audio_manager.play_sfx(&"prize")
	_spawn_care_reward(garden_comp, tool)
	if tool == &"fertilizer":
		Global.audio_manager.play_sfx(&"loadingbar_flower" if garden_comp.get_growth_stage() == ZenGardenData.GrowthStage.Small else &"plantgrow")
	scene.refresh_plant_visual(garden_comp)
	refresh_tool_banks()
	update_tutorial()


## 场景成为当前主场景后，初始化本次花园会话
func attach_scene(view: ZenGardenScene) -> void:
	view.plant_selected.connect(use_on)
	view.dialogue_line_shown.connect(_on_tutorial_dialogue_line)
	view.tree_exiting.connect(detach_scene.bind(view), CONNECT_ONE_SHOT)
	_enter_garden(view.scene_id)
	_open_plant_ui(view)
	var displayed_slots := {}
	for record in profile.zen_garden.plants:
		if record.scene_id != view.scene_id:
			continue
		var slot := record.slot_id
		var id := record.plant_id
		var definition := Global.entity_registry.get_definition(id)
		# 缺失实体或挂点只跳过展示，原始记录和占位保留。
		if displayed_slots.has(slot) or view.get_slot_node(slot) == null or definition == null or definition.category != &"plant":
			push_warning("花园植物缺失内容或挂点，保留记录：%s" % record.id)
			continue
		displayed_slots[slot] = true
		view.show_plant(record)
	refresh_tool_banks()
	stinky.attach(view, self)
	if (view is MushroomGarden or view is Aquarium) and not profile.unlocks.has(&"wheel_barrow"):
		show_hint("想要在花园之间搬运植物们，需要先在商店里买辆手推车！")
	Global.add_process_handler(update)
	if view is GreenHouse:
		start_adventure_tutorial.call_deferred(weakref(view))


## 退出场景
func detach_scene(view: ZenGardenScene) -> void:
	_sale_pending = false
	if is_instance_valid(_sale_dialog):
		Global.ui_manager.close_panel_instance(_sale_dialog)
	_sale_dialog = null
	_cancel_glove()
	stinky.detach()
	Global.remove_process_handler(update)
	view.plant_selected.disconnect(use_on)
	view.dialogue_line_shown.disconnect(_on_tutorial_dialogue_line)
	if _selected_bank != null:
		_selected_bank.set_selected(false)
	_selected_bank = null
	_placement_preview = null
	_need_refresh_left = 0.0
	tutorial_state = TutorialState.Off
	_close_plant_ui()
	_exit_garden()


func attach_wisdom_scene(view: TreeOfWisdomScene) -> void:
	_enter_garden(TreeOfWisdomScene.SCENE_ID)
	view.tree_exiting.connect(_exit_garden, CONNECT_ONE_SHOT)
	wisdom.attach(view)
	if view.is_intro_active():
		store_button.hide()
		view.intro_closed.connect(store_button.show, CONNECT_ONE_SHOT)


## 只有当前花园在线时推进需求刷新，场景不负责驱动玩法时钟。
func update(delta: float) -> void:
	stinky.update(delta)
	_update_placement_preview()
	_need_refresh_left -= delta
	if _need_refresh_left > 0.0:
		return
	_need_refresh_left = 1.0
	refresh_needs()
	update_tutorial()
	for plant in scene.get_plants():
		scene.refresh_plant_visual(Component.require_comp(plant, GardenComponent) as GardenComponent)


## 工具准入与库存属于花园机制，视图仅接收按钮状态和数量。
func refresh_tool_banks() -> void:
	var visible_banks: Array[ZenToolBank] = []
	for bank in tool_banks:
		var count: int = profile.zen_garden.consumables.get(bank.tool_id, 0)
		var consumable := bank.tool_id in [&"fertilizer", &"bug_spray", &"chocolate"]
		var owned := bank.tool_id == &"watering_can" or profile.unlocks.has(bank.tool_id)
		if consumable:
			owned = profile.unlocks.has(bank.tool_id) or profile.zen_garden.consumables.has(bank.tool_id)
		if bank.tool_id == &"money_sign":
			owned = profile.finished_adventure_count > 0
		bank.visible = owned
		if owned:
			visible_banks.append(bank)
		if not owned and _selected_bank == bank:
			bank.set_selected(false)
			_selected_bank = null
		if bank is WheelBarrowBank:
			bank.button.disabled = tutorial_talking or is_adventure_tutorial() or not profile.unlocks.has(&"wheel_barrow")
			bank.set_cargo(get_carried_plant())
			bank.set_count(-1)

			continue
		if bank is WateringCanBank:
			bank.set_golden(profile.unlocks.has(&"gold_watering_can"))
		bank.button.disabled = tutorial_talking or not owned
		bank.set_count(count if consumable else -1)
	# 工具从左向右紧排，只有全解锁时去掉起始留白。
	var x := 0.0 if visible_banks.size() == tool_banks.size() else 30.0
	for bank in visible_banks:
		bank.background.position.x = x
		x += bank.background.size.x


## 在水族馆使用搬运工具时，为空位绘制植物阴影。
func _refresh_placement_slots(selected: bool, view: ZenGardenScene) -> void:
	var indices: Array[StringName] = []
	if view is Aquarium:
		if selected:
			var occupied := profile.zen_garden.occupied_slots(view.scene_id)
			for slot in view.slot_ids:
				if not occupied.has(slot):
					indices.append(slot)
		view.show_placement_slots(indices)
	if _placement_preview != null:
		_placement_preview.queue_free()
		_placement_preview = null


func _update_placement_preview() -> void:
	var occupied := profile.zen_garden.occupied_slots(scene.scene_id)
	if _selected_bank == null or _selected_bank.tool_id not in [&"wheel_barrow", &"glove"]:
		return
	var record := _glove_record if _selected_bank.tool_id == &"glove" else get_carried_plant()
	if record == null:
		return
	var slot_id := scene.get_slot_at(scene.get_global_mouse_position())
	var slot := scene.get_slot_node(slot_id)
	var hovered := scene.get_viewport().gui_get_hovered_control()
	var allowed := slot != null and not occupied.has(slot_id) and (hovered == null or hovered == slot.hit_area)
	if allowed and _placement_preview == null:
		_placement_preview = scene.create_placement_preview(record)
	if _placement_preview == null:
		return
	var garden_comp := Component.require_comp(_placement_preview.plant, GardenComponent) as GardenComponent
	_placement_preview.visible = allowed and (not scene.aquatic_only or garden_comp.aquatic)
	if _placement_preview.visible:
		_placement_preview.global_position = slot.global_position
		_placement_preview.z_index = floori(slot.position.y)

func _spawn_care_reward(garden_comp: GardenComponent, tool: StringName) -> void:
	var id := &"coin_gold"
	var count := 1
	if tool == &"watering_can":
		id = &"coin_silver"
	elif tool == &"fertilizer":
		match garden_comp.get_growth_stage():
			ZenGardenData.GrowthStage.Medium: count = 2
			ZenGardenData.GrowthStage.Full:
				id = &"diamond"
				count = 1 if (garden_comp.get_parent() as Plant).entity_id == &"marigold" else 2
	elif garden_comp.aquatic:
		# 水生植物满足特殊需求额外奖励两枚金币
		count = 3
	for index in count:
		garden_comp.spawn_coin(id)


## 已实现且已购买的花园入口，视图不直接解释档案权益。
func get_garden_destinations() -> Array[StringName]:
	var result: Array[StringName] = []
	if is_adventure_tutorial():
		return result
	result.append(&"vanilla:greenhouse")
	if profile.unlocks.has(&"mushroom_garden"):
		result.append(&"vanilla:mushroom_garden")
	if profile.unlocks.has(&"aquarium_garden"):
		result.append(&"vanilla:aquarium")
	if profile.unlocks.has(&"wisdom_tree"):
		result.append(&"vanilla:tree_of_wisdom")
	return result


func switch_garden() -> void:
	if _sale_pending:
		return
	var destinations := get_garden_destinations()
	var index := destinations.find(_garden_scene_id)
	if index >= 0 and destinations.size() > 1:
		_switch_to_garden(destinations[(index + 1) % destinations.size()])


func _switch_to_garden(destination: StringName) -> void:
	if _switching_garden:
		return
	_switching_garden = true
	if not Global.scene_manager.change_scene(destination):
		_switching_garden = false


## 装载状态就在盆栽原记录上持久化，不再保存第二份货物数据或场景引用。
func get_carried_plant() -> ZenGardenData.PlantRecord:
	for record in profile.zen_garden.plants:
		if record.scene_id == &"vanilla:wheel_barrow":
			return record
	return null


func move_to_wheelbarrow(garden_comp: GardenComponent) -> bool:
	if garden_comp == null or get_carried_plant() != null or not profile.unlocks.has(&"wheel_barrow") \
			or is_adventure_tutorial():
		return false
	var record := garden_comp.record
	var old_container := record.scene_id
	var old_slot := record.slot_id
	if not profile.zen_garden.move_plant(record, &"vanilla:wheel_barrow", &"cargo"):
		return false
	if Global.game.player_manager.save_current_profile() != OK:
		record.scene_id = old_container
		record.slot_id = old_slot
		push_error("装车保存失败，植物保留在原花园。")
		return false
	scene.remove_plant(garden_comp)
	refresh_tool_banks()
	Global.audio_manager.play_sfx(&"plant")
	return true


func place_from_wheelbarrow(slot: StringName) -> bool:
	var occupied := profile.zen_garden.occupied_slots(scene.scene_id)
	if slot not in scene.slot_ids or occupied.has(slot) \
			or not profile.unlocks.has(&"wheel_barrow") or is_adventure_tutorial():
		return false
	var record := get_carried_plant()
	if (record == null):
		return false
	var plant := Global.entity_registry.create(record.plant_id, &"garden") as Plant
	var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
	if scene.aquatic_only and not garden_comp.aquatic:
		plant.free()
		show_hint("在这你只能种水生植物，这是在水下！")
		return false
	if not profile.zen_garden.move_plant(record, scene.scene_id, slot):
		plant.free()
		return false
	if Global.game.player_manager.save_current_profile() != OK:
		record.scene_id = &"vanilla:wheel_barrow"
		record.slot_id = &"cargo"
		plant.free()
		push_error("卸车保存失败，植物仍保留在独轮车。")
		return false
	scene.show_plant(record, plant)
	refresh_tool_banks()
	_play_planting_sound()
	return true


## 花园钱币立即入账；保存失败不阻止收集，余额保留在内存档案中。
func collect_money(coin: CurrencyCollectible) -> void:
	profile.coins += coin.coin_value
	if Global.game.player_manager.save_current_profile() != OK:
		push_error("花园钱币余额保存失败。")
	var bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	(Component.require_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent).collect_target = bank.collect_target.global_position
	bank.show_amount(profile.coins)


## 直接根据盆栽档案计算需求与隔日刷新，花园外查询复用同一套规则。
static func get_record_need(record: ZenGardenData.PlantRecord, aquatic: bool, sleeping: bool) -> ZenGardenData.Need:
	var now := int(Time.get_unix_time_from_system())
	if record.scene_id == &"vanilla:wheel_barrow":
		return ZenGardenData.Need.None
	var stage := record.growth_stage
	# 温室中的睡眠植物不开放成株养护，不通过字段是否存在推测植物种类。
	if sleeping and stage != ZenGardenData.GrowthStage.Sprout:
		return ZenGardenData.Need.None
	var fertilized := record.last_fertilized_time
	var fulfilled := record.last_need_fulfilled_time
	if (fertilized > 0 and now - fertilized < 3600) or (fulfilled > 0 and is_same_day_or_recent(now, fulfilled)):
		return ZenGardenData.Need.None
	# 成株水生植物无需浇水；小株和中株只有进入水族馆后才能继续施肥。
	if aquatic and stage != ZenGardenData.GrowthStage.Sprout:
		if stage == ZenGardenData.GrowthStage.Full:
			return record.need
		return ZenGardenData.Need.Fertilizer if record.scene_id == &"vanilla:aquarium" else ZenGardenData.Need.None
	if now - record.last_watered_time <= 15:
		return ZenGardenData.Need.None
	if record.times_watered < record.feedings_per_grow:
		return ZenGardenData.Need.Water
	if stage != ZenGardenData.GrowthStage.Full:
		return ZenGardenData.Need.Fertilizer
	return record.need

static func refresh_record_need(record: ZenGardenData.PlantRecord, aquatic: bool) -> bool:
	var now := int(Time.get_unix_time_from_system())
	if record.growth_stage != ZenGardenData.GrowthStage.Full:
		return false
	var previous := record.last_watered_time
	if previous > 0 and is_same_day_or_recent(now, previous):
		return false
	if aquatic:
		record.last_watered_time = now
		record.need = randi_range(ZenGardenData.Need.BugSpray, ZenGardenData.Need.Music) as ZenGardenData.Need
		return true
	if previous <= 0 or (record.times_watered == 0 and record.need == ZenGardenData.Need.None):
		return false
	record.times_watered = 0
	record.need = ZenGardenData.Need.None
	return true

static func is_same_day_or_recent(now: int, previous: int) -> bool:
	if now - previous < 3600:
		return true
	var offset := int(Time.get_time_zone_from_system().bias) * 60
	var today := Time.get_date_string_from_unix_time(now + offset)
	var day := Time.get_date_string_from_unix_time(previous + offset)
	return today <= day

## 主菜单查询所有花园的浇水需求，同时刷新离线跨日变化。
func plants_need_water() -> bool:
	var changed: Array[Dictionary] = []
	for record in profile.zen_garden.plants:
		var aquatic := Global.entity_registry.has_tag(record.plant_id, &"aquatic", &"classic")
		var previous := record.save()
		if refresh_record_need(record, aquatic):
			changed.append({"record": record, "previous": previous})
	if not changed.is_empty() and Global.game.player_manager.save_current_profile() != OK:
		for entry in changed:
			entry.record.restore(entry.previous)
		push_error("花园每日需求保存失败，已回退。")
	for record in profile.zen_garden.plants:
		var aquatic := Global.entity_registry.has_tag(record.plant_id, &"aquatic", &"classic")
		var sleeping := record.scene_id == &"vanilla:greenhouse" \
			and Global.entity_registry.has_tag(record.plant_id, &"nocturnal", &"classic")
		if get_record_need(record, aquatic, sleeping) == ZenGardenData.Need.Water:
			return true
	return false

## 定期刷新陆生盆栽的隔日需求，并一次性提交档案。
func refresh_needs() -> void:
	var changed: Array[Dictionary] = []
	for plant in scene.get_plants():
		var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
		var previous := garden_comp.record.save()
		if garden_comp.refresh_need():
			changed.append({"record": garden_comp.record, "previous": previous})
	if not changed.is_empty() and Global.game.player_manager.save_current_profile() != OK:
		for entry in changed:
			entry.record.restore(entry.previous)
		push_error("花园每日需求保存失败，已回退。")


## 冒险首次获得浇水壶后，花园教学为待完成的持久流程。
func is_adventure_tutorial() -> bool:
	return scene is GreenHouse and profile.adventure_level == 45 and not profile.completed_tutorials.get(&"zen_garden", false)


## 发放两盆教学金盏花并持久化，一次提交避免重入重复获得植物。
func initialize_tutorial_plants() -> bool:
	if not is_adventure_tutorial():
		return false
	if profile.completed_tutorials.get(&"zen_garden_plants", false):
		return true
	var created: Array[ZenGardenData.PlantRecord] = []
	if profile.zen_garden.plants.is_empty():
		var greenhouse := scene as GreenHouse
		var occupied := profile.zen_garden.occupied_slots(greenhouse.scene_id)
		var free_slots: Array[StringName] = []
		for slot in greenhouse.tutorial_slot_ids:
			if not occupied.has(slot):
				free_slots.append(slot)
		free_slots.shuffle()
		for slot in free_slots.slice(0, 2):
			created.append(profile.zen_garden.create_plant(&"marigold", greenhouse.scene_id, slot))
	profile.completed_tutorials[&"zen_garden_plants"] = true
	if Global.game.player_manager.save_current_profile() != OK:
		for record in created:
			profile.zen_garden.remove_plant(record.id)
		profile.completed_tutorials.erase(&"zen_garden_plants")
		push_error("保存花园教学植物失败。")
		return false
	for record in created:
		scene.show_plant(record)
	return true


## 戴夫说到赠送幼苗时才发放；重入演出不会重复领取。
func _on_tutorial_dialogue_line(index: int) -> void:
	if tutorial_state == TutorialState.Intro and index == 2:
		initialize_tutorial_plants()


## 对话结束后再开放工具；旧场景退出会取消等待。
func start_adventure_tutorial(view_ref: WeakRef) -> void:
	var expected_scene := view_ref.get_ref() as GreenHouse
	if expected_scene == null or scene != expected_scene or not is_adventure_tutorial():
		return
	if not profile.completed_tutorials.get(&"zen_garden_intro", false):
		_set_tutorial_state(TutorialState.Intro)
		var lines: Array[String] = []
		for index in range(2100, 2105):
			lines.append(_tutorial_text["CRAZY_DAVE_%d" % index])
		var completed: bool = await expected_scene.show_dave_dialogue(lines)
		if scene != expected_scene or not completed:
			return
		if not initialize_tutorial_plants():
			return
		profile.completed_tutorials[&"zen_garden_intro"] = true
		if Global.game.player_manager.save_current_profile() != OK:
			profile.completed_tutorials.erase(&"zen_garden_intro")
			push_error("保存花园对话进度失败。")
	elif not initialize_tutorial_plants():
		return
	# 重入从档案中的养护结果恢复阶段，不重复赠送物品。
	if profile.completed_tutorials.get(&"zen_garden_fertilizer", false):
		_set_tutorial_state(TutorialState.Completed if _all_tutorial_plants_grown() else TutorialState.FertilizePlants)
	else:
		_set_tutorial_state(TutorialState.PickupWater)
		for plant in scene.get_plants():
			var garden_comp := Component.require_comp(plant, GardenComponent) as GardenComponent
			if int(garden_comp.record.times_watered) > 0:
				_set_tutorial_state(TutorialState.KeepWatering)
				break
	update_tutorial()


func _all_tutorial_plants_grown() -> bool:
	for plant in scene.get_plants():
		if (Component.require_comp(plant, GardenComponent) as GardenComponent).get_growth_stage() == ZenGardenData.GrowthStage.Sprout:
			return false
	return not scene.get_plants().is_empty()


## 原版只要求任意一盆实际出现肥料需求，浇水冷却仍然生效。
func update_tutorial() -> void:
	if not is_adventure_tutorial():
		return
	if tutorial_state == TutorialState.KeepWatering:
		for plant in scene.get_plants():
			if (Component.require_comp(plant, GardenComponent) as GardenComponent).get_need() == ZenGardenData.Need.Fertilizer:
				_set_tutorial_state(TutorialState.VisitStore)
				break
	elif tutorial_state == TutorialState.FertilizePlants and _all_tutorial_plants_grown():
		_set_tutorial_state(TutorialState.Completed)


## 状态决定提示和入口；植物需求仍由 GardenComponent 判断。
func _set_tutorial_state(state: TutorialState) -> void:
	if tutorial_state == state:
		return
	tutorial_state = state
	var messages := {
		TutorialState.PickupWater: "ADVICE_ZEN_GARDEN_PICK_UP_WATER",
		TutorialState.WaterPlant: "ADVICE_ZEN_GARDEN_WATER_PLANT",
		TutorialState.KeepWatering: "ADVICE_ZEN_GARDEN_KEEP_WATERING",
		TutorialState.VisitStore: "ADVICE_ZEN_GARDEN_VISIT_STORE",
		TutorialState.FertilizePlants: "ADVICE_ZEN_GARDEN_FERTILIZE",
		TutorialState.Completed: "ADVICE_ZEN_GARDEN_CONTINUE_ADVENTURE",
	}
	var key: String = messages.get(state, "")
	show_tutorial_step(_tutorial_text.get(key, ""), state >= TutorialState.VisitStore,
		state == TutorialState.Completed, state == TutorialState.PickupWater,
		state in [TutorialState.VisitStore, TutorialState.Completed])
	refresh_tool_banks()


## 花园商店保留返回入口，首次教学免费给予原版五份肥料。
func open_store() -> void:
	if _garden_scene_id.is_empty() or _sale_pending:
		return
	if _garden_scene_id == TreeOfWisdomScene.SCENE_ID:
		_open_wisdom_store()
		return
	if tutorial_talking:
		return
	if is_adventure_tutorial() and tutorial_state < TutorialState.VisitStore:
		return
	var intro: Array = []
	if is_adventure_tutorial() and not profile.completed_tutorials.get(&"zen_garden_fertilizer", false):
		var previous: int = int(profile.zen_garden.consumables.get(&"fertilizer", 0))
		profile.zen_garden.consumables[&"fertilizer"] = maxi(0, 5)
		profile.completed_tutorials[&"zen_garden_fertilizer"] = true
		if Global.game.player_manager.save_current_profile() != OK:
			profile.zen_garden.consumables[&"fertilizer"] = maxi(0, previous)
			profile.completed_tutorials.erase(&"zen_garden_fertilizer")
			push_error("保存教学肥料失败。")
			return
		for index in range(2600, 2603):
			var text: String = _tutorial_text["CRAZY_DAVE_%d" % index]
			intro.append({"text": text,
				"handing_texture": preload("res://vanilla/global/shared_content/fertilizer/images/ZenGarden_fertilize_bag1.png"),
				"handing_offset": Vector2(-35, -73)} if index == 2601 else text)
	Global.scene_manager.change_scene_with_data(&"store", {"return_scene": _garden_scene_id,
		"focus_item": &"fertilizer", "intro_dialogue": intro, "garden_intro": not intro.is_empty(), "intro_hatch_line": 1 if not intro.is_empty() else -1,
		"return_label": _tutorial_text.STORE_BACK_TO_GAME})


func _open_wisdom_store() -> void:
	var view := Global.get_scene_root() as TreeOfWisdomScene
	var packed := Global.scene_manager.scene_dict.get(&"store") as PackedScene
	if view == null or packed == null or not _shop_panel.visible or not store_button.visible:
		return
	var store := packed.instantiate() as Store
	store.setup({"embedded": true, "focus_item": &"tree_food", "return_label": "返回"})
	var overlay := CanvasLayer.new()
	overlay.layer = 3
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	view.add_child(overlay)
	view.set_store_open(true)
	_menu_panel.hide()
	_shop_panel.hide()
	_garden_switch.hide()
	overlay.add_child(store)
	store.close_requested.connect(func() -> void:
		overlay.queue_free()
		_menu_panel.show()
		_shop_panel.show()
		_garden_switch.show()
		view.refresh_stock(int(profile.zen_garden.consumables.get(&"tree_food", 0)))
		view.set_store_open(false)
	, CONNECT_ONE_SHOT)



## 教学完成返回 5-5，智慧树返回温室，其余花园返回主菜单。
func leave() -> void:
	if _garden_scene_id.is_empty() or _sale_pending:
		return
	if _garden_scene_id == TreeOfWisdomScene.SCENE_ID:
		_switch_to_garden(&"vanilla:greenhouse")
	elif is_adventure_tutorial():
		if tutorial_state != TutorialState.Completed:
			return
		profile.completed_tutorials[&"zen_garden"] = true
		if Global.game.player_manager.save_current_profile() != OK:
			profile.completed_tutorials.erase(&"zen_garden")
			return
		Global.game.level_manager.enter_level(&"adventure_05_05")
	else:
		Global.scene_manager.change_scene(&"start_menu")


## 公共面板在花园内切换时保留，按新场景刷新按钮。
func _enter_garden(scene_id: StringName) -> void:
	_garden_scene_id = scene_id
	_switching_garden = false
	if _menu_panel == null:
		_menu_panel = Global.ui_manager.open_panel(&"game_menu_button") as GameMenuButton
		_menu_panel.enter(true)
		_shop_panel = Global.ui_manager.open_panel(&"zen_garden_shop_button") as ZenGardenShopButton
		_garden_switch = Global.ui_manager.open_panel(&"garden_switch") as GardenSwitch
		back_button = _menu_panel.button
		store_button = _shop_panel.button
		_menu_panel.pressed.connect(leave)
		_shop_panel.pressed.connect(open_store)
		_garden_switch.pressed.connect(switch_garden)
	_menu_panel.label.text = "禅境花园" if scene_id == TreeOfWisdomScene.SCENE_ID else "主菜单"
	for button in [back_button, store_button]:
		button.disabled = false
		button.visible = true
		button.modulate = Color.WHITE
	_garden_switch.button.visible = get_garden_destinations().size() > 1
	Global.game.main_music_playback.select_bgm(&"zen_garden")


func _exit_garden() -> void:
	_garden_scene_id = &""
	if _switching_garden:
		return
	for panel in [_menu_panel, _shop_panel, _garden_switch]:
		if is_instance_valid(panel):
			Global.ui_manager.close_panel_instance(panel)
	_menu_panel = null
	_shop_panel = null
	_garden_switch = null
	back_button = null
	store_button = null


func _open_plant_ui(view: ZenGardenScene) -> void:
	for id in [&"watering_can_bank", &"fertilizer_bank", &"bug_spray_bank", &"phonograph_bank", &"chocolate_bank",
			&"glove_bank", &"money_sign_bank", &"wheel_barrow_bank"]:
		var bank := Global.ui_manager.open_panel(id) as ZenToolBank
		_panels.append(bank)
		tool_banks.append(bank)
		bank.tool_clicked.connect(func(_id: StringName) -> void: select_tool(bank))
		if bank is WheelBarrowBank:
			bank.selection_changed.connect(_refresh_placement_slots.bind(view))
	_panels.append(Global.ui_manager.open_panel(&"coin_bank", {"persistent": false, "display_duration": 10.0}))


func _close_plant_ui() -> void:
	if _tutorial_flash != null:
		_tutorial_flash.kill()
	_tutorial_flash = null
	if is_instance_valid(_tutorial_arrow):
		_tutorial_arrow.queue_free()
	_tutorial_arrow = null
	for panel in _panels:
		if is_instance_valid(panel):
			Global.ui_manager.close_panel_instance(panel)
	_panels.clear()
	tool_banks.clear()


func show_hint(message: String) -> void:
	var panel := Global.ui_manager.open_panel(&"tutorial_message", {
		"text": message,
		"duration": 5.0,
	})
	if panel != null and not _panels.has(panel):
		_panels.append(panel)


func show_tutorial_step(message: String, can_store: bool, can_continue: bool, pickup_water := false, flash_store := false, fast := false) -> void:
	back_button.disabled = not can_continue
	back_button.visible = can_continue
	_menu_panel.label.text = _tutorial_text.CONTINUE_BUTTON
	store_button.disabled = not can_store
	store_button.visible = can_store
	if _tutorial_flash != null:
		_tutorial_flash.kill()
	back_button.modulate = Color.WHITE
	store_button.modulate = Color.WHITE
	var flashing: Control = back_button if can_continue else (store_button if can_store and flash_store else null)
	if flashing != null:
		_tutorial_flash = back_button.create_tween().set_loops()
		_tutorial_flash.tween_property(flashing, "modulate", Color.BLACK, 0.375)
		_tutorial_flash.tween_property(flashing, "modulate", Color.WHITE, 0.375)
	if is_instance_valid(_tutorial_arrow):
		_tutorial_arrow.queue_free()
	if pickup_water:
		for bank in tool_banks:
			if bank.tool_id != &"watering_can":
				continue
			_tutorial_arrow = TextureRect.new()
			_tutorial_arrow.texture = preload("res://vanilla/cards/down_arrow.png")
			_tutorial_arrow.flip_v = true
			_tutorial_arrow.modulate = Color(1, 0.9, 0.4)
			_tutorial_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bank.button.add_child(_tutorial_arrow)
			# SeedPacketPick 的发射中心在提示点右 25、下 80，贴图垂直翻转。
			_tutorial_arrow.position = Vector2(35, 90) - _tutorial_arrow.texture.get_size() * 0.5
			var arrow_y := _tutorial_arrow.position.y
			var bounce := _tutorial_arrow.create_tween().set_loops()
			bounce.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			bounce.tween_property(_tutorial_arrow, "position:y", arrow_y + 10.0, 0.2)
			bounce.tween_property(_tutorial_arrow, "position:y", arrow_y, 0.2)
	Global.ui_manager.close_panel(&"tutorial_message")
	if message.is_empty():
		return
	var panel := Global.ui_manager.open_panel(&"tutorial_message", {"text": message,
		"duration": 5.0 if can_continue or fast else 15.0})
	if panel and not _panels.has(panel):
		_panels.append(panel)

func get_selected_tool() -> StringName:
	return _selected_bank.tool_id if _selected_bank != null else &""

func clear_selected_tool() -> void:
	_cancel_glove()
	if _selected_bank != null:
		_selected_bank.set_selected(false)
	_selected_bank = null

func _feed_plant_chocolate(garden_comp: GardenComponent) -> void:
	if garden_comp == null or not garden_comp.can_have_chocolate():
		return
	var amount := int(profile.zen_garden.consumables.get(&"chocolate", 0))
	if amount <= 0:
		return
	var previous := garden_comp.record.last_chocolate_time
	garden_comp.record.last_chocolate_time = int(Time.get_unix_time_from_system())
	profile.zen_garden.consumables[&"chocolate"] = amount - 1
	if Global.game.player_manager.save_current_profile() != OK:
		garden_comp.record.last_chocolate_time = previous
		profile.zen_garden.consumables[&"chocolate"] = amount
		push_error("巧克力喂食保存失败，已回退。")
		return
	garden_comp.begin_chocolate_effect()
	clear_selected_tool()
	refresh_tool_banks()
	show_chocolate_effect((garden_comp.get_parent() as Plant).global_position)

func show_chocolate_effect(point: Vector2) -> void:
	var effect := Global.entity_registry.create(&"present_pickup") as Node2D
	scene.add_child(effect)
	effect.global_position = point
	effect.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	Global.audio_manager.play_sfx(&"wakeup")

func _cancel_glove() -> void:
	_glove_record = null
	if is_instance_valid(_placement_preview):
		_placement_preview.queue_free()
	_placement_preview = null

func _use_glove(garden_comp: GardenComponent, point: Vector2) -> void:
	if is_adventure_tutorial():
		return
	if _glove_record == null:
		if garden_comp != null:
			Global.audio_manager.play_sfx(&"tap")
			_glove_record = garden_comp.record
		return
	if point == Vector2.INF:
		return
	var slot_id := scene.get_slot_at(point)
	if slot_id == _glove_record.slot_id:
		clear_selected_tool()
		return
	if slot_id not in scene.slot_ids or profile.zen_garden.occupied_slots(scene.scene_id).has(slot_id):
		return
	var previous_slot := _glove_record.slot_id
	_glove_record.slot_id = slot_id
	if Global.game.player_manager.save_current_profile() != OK:
		_glove_record.slot_id = previous_slot
		push_error("手套搬运保存失败，植物保留原位。")
		return
	var source := scene.get_slot_node(previous_slot)
	var destination := scene.get_slot_node(slot_id)
	var plant := source.plant
	source.plant = null
	plant.reparent(destination)
	source.clear()
	destination.show_plant(plant)
	var moved := Component.require_comp(plant, GardenComponent) as GardenComponent
	moved.rebuild_visuals()
	scene.refresh_plant_visual(moved)
	clear_selected_tool()
	_play_planting_sound()

func _request_sale(garden_comp: GardenComponent) -> void:
	if not _can_sell(garden_comp) or _sale_pending:
		return
	var view := scene
	var owner_profile := profile
	var price := garden_comp.get_sell_price()
	var record := garden_comp.record
	clear_selected_tool()
	_sale_pending = true
	var entry_id := String(record.plant_id)
	if not entry_id.contains(":"):
		entry_id = "vanilla:" + entry_id
	var entry := Global.game.almanac_manager.entries.get(StringName(entry_id)) as AlmanacPlantEntry
	var plant_name := entry.display_name if entry != null else str(record.plant_id)
	if record.growth_stage == ZenGardenData.GrowthStage.Sprout:
		plant_name = "金盏花之芽" if record.plant_id == &"marigold" else "芽"
	var shown := await view.show_sale_offer("我给你 $%d来换 %s！" % [price, plant_name])
	if not shown or not _sale_pending or scene != view or profile != owner_profile:
		if scene == view:
			_sale_pending = false
		if shown and is_instance_valid(view) and view.is_inside_tree():
			view.close_sale_offer()
		return
	_sale_dialog = Global.ui_manager.open_panel(&"dialog", {
		"title": "确定？",
		"content": "把这株植物卖给疯狂戴夫？",
		"button_count": 2,
		"button_text": ["是", "否"],
	}) as Dialog
	_sale_dialog.background.position += Vector2(120, 60)
	var bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	if bank != null:
		bank.show_amount(profile.coins)
	_sale_dialog.left_button_pressed.connect(_finish_sale.bind(true, garden_comp, price, owner_profile, view), CONNECT_ONE_SHOT)
	_sale_dialog.right_button_pressed.connect(_finish_sale.bind(false, garden_comp, price, owner_profile, view), CONNECT_ONE_SHOT)

func _can_sell(garden_comp: GardenComponent) -> bool:
	return scene != null and is_instance_valid(garden_comp) and garden_comp.record != null \
		and profile.finished_adventure_count > 0 and not is_adventure_tutorial() \
		and scene.slots.is_ancestor_of(garden_comp) \
		and profile.zen_garden.find_plant(garden_comp.record.id) == garden_comp.record \
		and garden_comp.record.scene_id == scene.scene_id

func _finish_sale(accepted: bool, garden_comp: GardenComponent, price: int,
		owner_profile: PlayerProfile, view: ZenGardenScene) -> void:
	if not _sale_pending:
		return
	_sale_pending = false
	if is_instance_valid(_sale_dialog):
		Global.ui_manager.close_panel_instance(_sale_dialog)
	_sale_dialog = null
	if accepted and profile == owner_profile and scene == view:
		_sell_plant(garden_comp, price)
	if is_instance_valid(view) and view.is_inside_tree():
		view.close_sale_offer()

## 长期记录与余额一起落盘；失败时恢复原对象及其顺序，场景保持原样。
func _sell_plant(garden_comp: GardenComponent, price: int) -> bool:
	if not _can_sell(garden_comp) or price != garden_comp.get_sell_price():
		return false
	var record := garden_comp.record
	var index := profile.zen_garden.plants.find(record)
	var previous_coins := profile.coins
	profile.zen_garden.plants.remove_at(index)
	profile.coins = mini(profile.coins + price, 999990)
	if Global.game.player_manager.save_current_profile() != OK:
		profile.coins = previous_coins
		profile.zen_garden.plants.insert(index, record)
		push_error("植物出售保存失败，已恢复植物与余额。")
		return false
	scene.remove_plant(garden_comp)
	var bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	if bank != null:
		bank.show_amount(profile.coins)
	Global.audio_manager.play_sfx(&"shovel_use")
	refresh_tool_banks()
	return true

func _play_planting_sound() -> void:
	Global.audio_manager.play_sfx(&"plant_water" if scene.aquatic_only else (&"ceramic" if scene.scene_id == &"vanilla:greenhouse" else &"plant"))
