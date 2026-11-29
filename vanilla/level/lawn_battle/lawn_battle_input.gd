class_name LawnBattleInput extends RefCounted
## 管理本局快捷键及互斥的持卡、铲子交互。

## 选中第 [param card_index] 张卡时触发
signal card_picked_up(card_index: int)
signal seed_bank_card_rejected(card: Card)
signal shovel_picked_up
signal shovel_put_away

## 1-9槽位的快捷键id
const CARD_SHORTCUTS: Array[StringName] = [
	&"vanilla:select_card_1",
	&"vanilla:select_card_2",
	&"vanilla:select_card_3",
	&"vanilla:select_card_4",
	&"vanilla:select_card_5",
	&"vanilla:select_card_6",
	&"vanilla:select_card_7",
	&"vanilla:select_card_8",
	&"vanilla:select_card_9",
]

## 对工具悬停植物叠加的颜色
const SHOVEL_HIGHLIGHT := Color(1.0, 1.0, 1.0, 196.0 / 255.0)

var _level_ref: WeakRef
var level: LawnBattleLevel:
	get:
		return _level_ref.get_ref() as LawnBattleLevel
var _active_placer: PlantPlacer
var _active_card: Card
var _suppress_placement_cancel_sound := false
var _shovel_active: bool = false
var _shovel_highlighted_plant: Plant
var _seed_bank: SeedBank
var _conveyor: ConveyorBelt
var _upgrade_pickup_advice: TutorialMessage
var _shown_upgrade_pickup_advice: Dictionary[StringName, bool] = {}
var _placement_advice: TutorialMessage
var _shown_placement_advice: Dictionary[StringName, bool] = {}

func _init(battle_level: LawnBattleLevel) -> void:
	_level_ref = weakref(battle_level)

func bind_cards(bank: SeedBank, conveyor: ConveyorBelt = null) -> void:
	_seed_bank = bank
	_conveyor = conveyor
	level.add_input_handler(_on_shortcut_input)

func stop() -> void:
	level.remove_input_handler(_on_shortcut_input)
	_finish_shoveling()
	_suppress_placement_cancel_sound = true
	cancel_active_placement()
	_suppress_placement_cancel_sound = false
	_seed_bank = null
	_conveyor = null


func is_plant_placement_active() -> bool:
	return _active_placer != null


func _on_shortcut_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	# 快捷切换铲子
	if event.is_action_pressed(&"vanilla:toggle_shovel"):
		if not toggle_shovel():
			return
		level.board.get_viewport().set_input_as_handled()
		return
	var seed_bank := _seed_bank
	var card_count := seed_bank.cards.size() if seed_bank != null \
		else _conveyor.cards.size() if is_instance_valid(_conveyor) else 0
	# 快捷选中卡槽卡片
	for slot_index in mini(CARD_SHORTCUTS.size(), card_count):
		if event.is_action_pressed(CARD_SHORTCUTS[slot_index]):
			if seed_bank != null:
				pick_seed_bank_card(slot_index)
			else:
				_conveyor.press_card(slot_index)
			level.board.get_viewport().set_input_as_handled()
			return

func pick_seed_bank_card(card_index: int) -> void:
	var seed_bank := _seed_bank
	if not is_instance_valid(seed_bank) or card_index < 0 or card_index >= seed_bank.cards.size():
		return
	if _shovel_active:
		_finish_shoveling()
	var card := seed_bank.cards[card_index]
	if card == null or card.card_entity.is_empty():
		return
	if card == _active_card:
		cancel_active_placement()
		return
	if not card.enabled:
		Global.audio_manager.play_sfx(&"buzzer")
		seed_bank_card_rejected.emit(card)
		return
	cancel_active_placement()
	if _begin_card_placement(card, func() -> void: card.start_cooldown(), Callable(), card is UpgradeCard):
		card_picked_up.emit(card_index)


## 开始放置一张由传送带等外部容器管理的卡片。
##
## 只有放置成功才调用 consumed；取消后调用可选的 cancelled，由原容器恢复卡片。
func begin_external_card_placement(
		card: Card,
		consumed: Callable,
		cancelled := Callable(),
) -> void:
	if card != null and card == _active_card:
		cancel_active_placement()
		return
	if card == null or card.card_entity.is_empty() or not card.enabled:
		if cancelled.is_valid():
			cancelled.call()
		return
	_finish_shoveling()
	# 新卡已由掉落物标记为拾取，取消旧会话后必须继续接管新卡。
	if _active_placer != null:
		_active_placer.cancelled.emit()
	if not _begin_card_placement(card, consumed, cancelled) and cancelled.is_valid():
		cancelled.call()


## 取消当前放置会话；特殊关卡在保存前调用可把一次性卡牌退回场地。
func cancel_active_placement() -> void:
	if _active_placer != null:
		_active_placer.cancelled.emit()



func _begin_card_placement(
		card: Card,
		consumed: Callable,
		cancelled := Callable(),
		check_upgrade_source := false,
) -> bool:

	var candidate := level.planting.prepare_plant(card.card_entity, card.entity_scenario)
	if candidate == null:
		return false
	if check_upgrade_source:
		var requirement := Component.get_comp(candidate, PlantUpgradeRequirementComponent) as PlantUpgradeRequirementComponent
		if requirement != null and requirement.enabled and not level.planting.has_upgrade_location(candidate):
			if not _shown_upgrade_pickup_advice.has(card.card_entity):
				_shown_upgrade_pickup_advice[card.card_entity] = true
				_upgrade_pickup_advice = _show_advice(_get_upgrade_advice(requirement), 15.0)
			candidate.free()
			return false
		if is_instance_valid(_upgrade_pickup_advice):
			Global.ui_manager.close_panel_instance(_upgrade_pickup_advice)
			_upgrade_pickup_advice = null
	var cursor_layer := CanvasLayer.new()
	cursor_layer.layer = 20
	level.board.add_child(cursor_layer)
	var puppet := _spawn_plant_preview(card, cursor_layer)
	var ghost := _spawn_plant_preview(card)
	Global.audio_manager.play_sfx(&"seedlift")
	card.fill_cooldown()

	var placer := PlantPlacer.new()
	placer.rejected.connect(_show_planting_advice.bind(candidate, card.entity_scenario))
	placer.confirmed.connect(func(col: int, row: int):
		_finish_placement(cursor_layer, ghost)
		var planted := level.planting.plant_card(candidate, card, Vector2i(col, row))
		if planted != null:
			if is_instance_valid(_placement_advice):
				Global.ui_manager.close_panel_instance(_placement_advice)
				_placement_advice = null
			consumed.call()
		else:
			candidate.free()
			_return_card(card, cancelled)
	)
	placer.cancelled.connect(func():
		_finish_placement(cursor_layer, ghost)
		candidate.free()
		_return_card(card, cancelled)
		if not _suppress_placement_cancel_sound:
			Global.audio_manager.play_sfx(&"seed_drop")
	)
	placer.start(
		puppet,
		ghost,
		level.board,
		func(coord: Vector2i) -> PlantingPlan: return level.planting.query(candidate, coord),
	)
	_active_placer = placer
	_active_card = card
	return true


func _show_planting_advice(plan: PlantingPlan, candidate: Plant, scenario: StringName) -> void:
	if level.phase != LawnBattleLevel.Phase.Playing:
		return
	var board := level.board
	var coord := plan.failure_coord
	var text: String
	var advice_id: StringName
	match plan.failure:
		&"requires_water", &"requires_open_water":
			match candidate.entity_id:
				&"lilypad": text = "睡莲只能种在水里"
				&"tangle_kelp": text = "缠绕水草只能种在水里"
				&"sea_shroom": text = "海蘑菇只能种在水里"
				_: text = "这种植物只能种在水里"
			advice_id = StringName("water:%s" % candidate.entity_id)
		&"requires_land":
			text = "地刺只能种在坚固的地面上"
			advice_id = &"not_on_water"
		&"requires_solid_ground":
			text = "土豆类不能种在睡莲上" if candidate.entity_id == &"potato_mine" else "地刺只能种在坚固的地面上"
			advice_id = &"mine_on_support" if candidate.entity_id == &"potato_mine" else &"needs_ground"
		&"missing_support":
			text = "请先种睡莲" if board.is_water_row(coord.y) else "请先种花盆"
			advice_id = &"not_on_water" if board.is_water_row(coord.y) else &"needs_pot"
		&"missing_sleeping_target":
			text = "咖啡豆只能种在睡觉中的蘑菇上"
			advice_id = &"sleeping_target"
		&"missing_upgrade_target":
			var requirement := Component.get_comp(candidate, PlantUpgradeRequirementComponent) as PlantUpgradeRequirementComponent
			text = _get_upgrade_advice(requirement)
			advice_id = StringName("upgrade:%s" % candidate.entity_id)
		&"blocked_ground":
			if board.get_crater_at(coord) != null:
				text = "你不能种在那里" if board.is_water_row(coord.y) else "你不能把植物种在弹坑里"
				advice_id = &"pool_crater" if board.is_water_row(coord.y) else &"land_crater"
			else:
				text = "你不能种在那里"
		&"blocked_by_level":
			if scenario == &"wallnut_bowling":
				text = "在红线的左边才能放坚果墙"
				advice_id = &"bowling_line"
			elif candidate.has_tag(&"grave_remover") and board.get_tombstone_at(coord) == null:
				text = "墓碑吞噬者只能种在墓碑上"
				advice_id = &"needs_grave"
			elif board.get_tombstone_at(coord) != null:
				text = "你不能把植物种在墓碑上"
				advice_id = &"occupied_grave"
			else:
				text = "你不能种在那里"
		&"occupied", &"occupied_bottom":
			return
		_:
			return
	if not advice_id.is_empty():
		if _shown_placement_advice.has(advice_id):
			return
		_shown_placement_advice[advice_id] = true
	_placement_advice = _show_advice(text)


func _get_upgrade_advice(requirement: PlantUpgradeRequirementComponent) -> String:
	var plant_name := "基础植物"
	if requirement != null:
		var source_id := String(requirement.source_id)
		var entry_id := StringName(source_id if source_id.contains(":") else "vanilla:%s" % source_id)
		var entry := Global.game.almanac_manager.entries.get(entry_id) as AlmanacEntry
		if entry != null:
			plant_name = entry.display_name
	return "只能种在%s上" % plant_name


func _show_advice(text: String, duration := 5.0) -> TutorialMessage:
	level.ui.clear_message()
	return Global.ui_manager.open_panel(&"tutorial_message", {
		"text": text,
		"duration": duration,
	}) as TutorialMessage


func _spawn_plant_preview(card: Card, parent: Node = null) -> Plant:
	var node := card.preview_scene.instantiate() if card.preview_scene else \
		Global.entity_registry.create_without_components(card.card_entity)
	var preview := node as Plant
	if preview != null:
		var preview_parent := parent if parent != null else level.board
		preview_parent.add_child(preview)
		# AnimationTree、Shadow、标记点等导出节点引用在场景入树时解析。
		# 预览配置会操作这些节点，因此必须先挂载预览，再调用 setup_preview()。
		preview.setup_preview()
		if card is ImitaterCard:
			preview.set_imitated(true)
	elif node != null:
		node.free()
	return preview


func _return_card(card: Card, cancelled: Callable) -> void:
	card.reset_cooldown()
	if cancelled.is_valid():
		cancelled.call()


func _finish_placement(cursor_layer: CanvasLayer, ghost: Entity) -> void:
	_active_placer.stop()
	cursor_layer.queue_free()
	ghost.queue_free()
	_active_placer = null
	_active_card = null

func toggle_shovel() -> bool:
	var shovel_bank := Global.ui_manager.get_panel("shovel_bank") as ShovelBank
	if shovel_bank == null:
		return false
	if _shovel_active:
		Global.audio_manager.play_sfx(&"tap2")
		_finish_shoveling()
		return true
	cancel_active_placement()
	_shovel_active = true
	shovel_bank.set_selected(true)
	Global.audio_manager.play_sfx("shovel_pickup")
	level.add_input_handler(_on_shovel_input)
	level.add_process_handler(_update_shovel_hover)
	_update_shovel_hover(0.0)
	shovel_picked_up.emit()
	return true

# 铲子无论是否命中植物，左键使用一次后都会自动放回，右键直接取消。
func _on_shovel_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_pos := (Global.get_scene_root() as Node2D).get_global_mouse_position()
		if level.planting.shovel_at(mouse_pos) != null:
			Global.audio_manager.play_sfx("shovel_use")
		else:
			Global.audio_manager.play_sfx(&"tap2")
		_finish_shoveling()
		level.board.get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		Global.audio_manager.play_sfx(&"tap2")
		_finish_shoveling()
		level.board.get_viewport().set_input_as_handled()


func _finish_shoveling() -> void:
	if not _shovel_active:
		return
	_shovel_active = false
	level.remove_input_handler(_on_shovel_input)
	level.remove_process_handler(_update_shovel_hover)
	_set_shovel_highlight(null)
	var shovel_bank := Global.ui_manager.get_panel("shovel_bank") as ShovelBank
	if shovel_bank != null:
		shovel_bank.set_selected(false)
	shovel_put_away.emit()

func _update_shovel_hover(_delta: float) -> void:
	var mouse_pos := (Global.get_scene_root() as Node2D).get_global_mouse_position()
	_set_shovel_highlight(level.planting.get_shovel_target_at(mouse_pos))

func _set_shovel_highlight(plant: Plant) -> void:
	if plant == _shovel_highlighted_plant:
		return
	if is_instance_valid(_shovel_highlighted_plant):
		_shovel_highlighted_plant.body.remove_blend_texture_add(&"shovel_hover")
	_shovel_highlighted_plant = plant
	if is_instance_valid(_shovel_highlighted_plant):
		_shovel_highlighted_plant.body.set_blend_texture_add(
			&"shovel_hover",
			SHOVEL_HIGHLIGHT,
		)
