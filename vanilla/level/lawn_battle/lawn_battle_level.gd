@abstract class_name LawnBattleLevel extends Level
## 草坪战斗的流程与机制装配入口

## 关卡阶段切换时触发
signal phase_changed(phase: Phase)

## 玩家种下一株植物后发出
signal plant_placed(plant_id: StringName, grid_coord: Vector2i)

## 玩家收集一个阳光后发出
signal sun_collected(value: int)

## 玩家用铲子移除植物后发出
signal plant_shoveled(plant_id: StringName, grid_coord: Vector2i)

enum Phase {
	None,
	Preview,
	SeedSelection,
	Preparing,
	Playing,
	RewardPending,
	RewardPresentation,
	Losing,
	Lost,
}

## 关卡当前的阶段
var phase: Phase = Phase.None

## 关卡玩法配置
var config: LawnBattleConfig

## 当前战场
var board: Board

## 关卡开始后经过的时间
var elapsed_time := 0.0

## 关卡相关成就管理
var battle_achievements := BattleAchievements.new()

## 长期击杀统计的战场事件订阅。
var battle_statistics := BattleStatistics.new()

## 关卡相关指令管理
var commands: BattleCommands

## 种植植物的辅助逻辑
var planting: PlantingService

## 阳光和钱币管理
var economy: BattleEconomy

## UI管理
var ui: LawnBattleUI

## 僵尸预览管理
var zombie_preview: ZombiePreview

## 玩法规则实例
var rules: Array[LawnBattleRule] = []

## 关卡开始前的演出等准备步骤
var _battle_process_handlers: Array[Callable] = []
var preparation_steps: Array[Callable] = []

# 未加载的规则原始数据
var _retained_rule_data: Dictionary = {}

## 具体关卡负责打开场景、装配战场，以及选择新局或读档流程。
@abstract func start() -> void

## 切换到配置指定的场地，等待战场入树后返回。
func open_battle_field(settings: LawnBattleConfig) -> Board:
	if _is_exiting() or Global.game.level != self:
		return null
	var tree := Global.get_tree()
	if not Global.scene_manager.change_scene(settings.field_name):
		push_error("关卡 %s 无法打开战场 %s。" % [definition.id, settings.field_name])
		quit()
		return null
	await tree.scene_changed
	if _is_exiting() or Global.game.level != self:
		return null
	var field := tree.current_scene as Board
	if field == null:
		push_error("场景 %s 的根节点必须是 Board。" % settings.field_name)
		quit()
	return field


func _setup(board: Board, config: LawnBattleConfig) -> void:
	self.board = board
	self.config = config

	planting = PlantingService.new(self)
	commands = BattleCommands.new(self)
	economy = BattleEconomy.new()
	economy.set_sun(config.initial_sun)
	battle_achievements.bind_battle(board, economy, config)
	battle_statistics.bind_battle(board, Global.game.player_manager.current_profile)
	zombie_preview = ZombiePreview.new(board)
	ui = LawnBattleUI.new(self)

	add_process_handler(_update_battle)
	add_process_handler(_update_clock)
	add_process_handler(_update_music)

	var pending_rules: Array[LawnBattleRule] = []
	var pending_configs: Array[LawnBattleRuleConfig] = []
	var rule_ids: Array[StringName] = []
	var rule_errors := PackedStringArray()
	for rule_config in config.rules:
		if rule_config == null:
			rule_errors.append("规则列表含空配置。")
			continue
		if rule_ids.has(rule_config.rule_id):
			rule_errors.append("规则 %s 重复配置。" % rule_config.rule_id)
			continue
		rule_ids.append(rule_config.rule_id)
		var rule := Global.game.rule_registry.create(rule_config.rule_id, rule_config)
		if rule == null:
			rule_errors.append("规则 %s 未注册或工厂无效。" % rule_config.rule_id)
			continue
		pending_rules.append(rule)
		pending_configs.append(rule_config)
	rules = pending_rules
	for index in rules.size():
		for error in rules[index].validate(self, pending_configs[index]):
			rule_errors.append("规则 %s：%s" % [rules[index].rule_id, error])
	if not rule_errors.is_empty():
		rules = []
		var level_name := Global.game.level_manager.current_level_id if Global.game.level_manager != null else definition.id
		for error in rule_errors:
			push_error("草坪关卡 %s（%s）初始化失败：%s" % [level_name, config.resource_path, error])
		quit()
		return

	for index in pending_rules.size():
		var rule := pending_rules[index]
		rule.setup(self, pending_configs[index])
		if _is_exiting():
			return

	commands.register_commands()
	ui.quit_requested.connect(_quit_to_menu.bind(true))
	ui.restart_requested.connect(_restart)

## 返回选卡警告，空字符串表示推荐；具体关卡可覆写。
func get_seed_warning(plant_id: StringName, selected_ids: Array[StringName]) -> String:
	var registry := Global.entity_registry
	var tags := registry.get_tags(plant_id, &"classic")
	if config.mushrooms_sleep and &"nocturnal" in tags:
		var can_wake := false
		for selected_id in selected_ids:
			if registry.has_tag(selected_id, &"wakes_mushrooms", &"classic"):
				can_wake = true
				break
		if not can_wake:
			return "夜行性的——在白天会睡觉"
	var roof := board.requires_bottom_support(Vector2i.ZERO)
	if (&"wakes_mushrooms" in tags and not config.mushrooms_sleep) \
			or (&"grave_remover" in tags and get_rule(&"vanilla:graves") == null) \
			or (&"fog_light" in tags and get_rule(&"vanilla:fog") == null) \
			or (&"roof_support" in tags and not roof) \
			or (&"requires_flat_ground" in tags and roof) \
			or (&"aquatic" in tags and not board.has_water_rows()):
		return "不推荐在此关使用"
	return ""

func get_rule(rule_id: StringName) -> LawnBattleRule:
	for rule in rules:
		if rule.rule_id == rule_id:
			return rule
	return null


## 有延迟出怪的规则可实现 has_pending_spawns() -> bool，供关卡结算时查询。
func has_pending_spawns() -> bool:
	for rule in rules:
		if rule.has_method(&"has_pending_spawns") and bool(rule.call(&"has_pending_spawns")):
			return true
	return false

func _start_game() -> void:
	ui.initialize_card_cooldowns()
	_set_phase(Phase.Playing)
	ui.enter_game()
	economy.set_sun(config.initial_sun)
	_activate_runtime()

func pause() -> void:
	if lifecycle == Lifecycle.Active and phase not in [Phase.Losing, Phase.Lost]:
		Global.audio_manager.play_sfx(&"pause")
	if lifecycle == Lifecycle.Active and phase in [Phase.Playing, Phase.RewardPending]:
		Global.audio_manager.bgm_player.stream_paused = true
		Global.game.main_music_playback.set_paused(true)
	super.pause()

func resume() -> void:
	if lifecycle == Lifecycle.Active and phase in [Phase.Playing, Phase.RewardPending]:
		Global.audio_manager.bgm_player.stream_paused = false
		Global.game.main_music_playback.set_paused(false)
	super.resume()

## 正式胜负结算统一清理本关快照；中途保存退出保留进度。
func complete(result: StringName) -> void:
	if lifecycle != Lifecycle.Exited and completion_result.is_empty() and result in [&"win", &"lose"]:
		Global.game.save_manager.delete(definition.id)
	super.complete(result)


func quit() -> void:
	if _is_exiting():
		return

	# 先终止运行与异步流程，后续清理不会再推进战斗
	Global.audio_manager.bgm_player.stream_paused = false
	Global.game.main_music_playback.stop_battle()
	super.quit()
	battle_achievements.unbind_battle()
	battle_statistics.unbind_battle()

	# 停止交互和规则，断开它们向关卡发出的信号。
	if ui != null:
		ui.stop()
		disconnect_owned_signals(ui)
	for rule in rules:
		rule.stop()
		rule.dispose()
		disconnect_owned_signals(rule)
	Global.command_manager.unregister_scope(&"classic_level")

	# 清空机制持有的扩展回调，释放闭包可能捕获的关卡和规则。
	if planting != null:
		planting.blockers.clear()
		planting.replacement_blockers.clear()
	_battle_process_handlers.clear()
	preparation_steps.clear()
	rules.clear()

	# 最后释放场景；规则停止时仍可通过关卡访问场地。
	if is_instance_valid(board):
		board.queue_free()
	board = null



## 收集结果通过关卡信号提供给教程等流程，数值结算由经济机制负责。
func collect_sun(sun: Sun) -> void:
	economy.collect_sun(sun)
	sun_collected.emit(sun.sun_value)


func collect_money(coin: CurrencyCollectible) -> void:
	economy.collect_money(coin)


func register_preparation_step(step: Callable) -> void:
	if not preparation_steps.has(step):
		preparation_steps.append(step)


func unregister_preparation_step(step: Callable) -> void:
	preparation_steps.erase(step)


## 冒险与生存共用玩家已解锁和已购买的选卡范围。
func get_unlocked_seed_ids() -> Array[StringName]:
	var profile := Global.game.player_manager.current_profile
	var arrangement := Global.game.card_manager.get_default_arrangement()
	var unlocked: Array[StringName] = []
	for card_id: StringName in arrangement.values():
		if profile.unlocks.has(card_id):
			unlocked.append(card_id)
	if &"imitater" not in unlocked and profile.unlocks.has(&"imitater"):
		unlocked.append(&"imitater")
	return unlocked


## 选卡后返回草坪，卡片在镜头回移的后 1.25 秒内变暗。
func return_from_seed_selection() -> void:
	board.camera.move_back(1.5)
	await wait_for(0.25)
	if _is_exiting():
		return
	ui.darken_seed_bank_cards(1.25)
	await wait_for(1.25)


func _run_preparation_steps() -> void:
	# 使用副本顺序执行，允许动作执行期间修改登记列表。
	for step in preparation_steps.duplicate():
		await step.call()
		if _is_exiting():
			return

#endregion

#region 保存与恢复

func can_save_progress() -> bool:
	return lifecycle == Lifecycle.Active and phase not in [Phase.Losing, Phase.Lost]


func save() -> Dictionary:
	if not can_save_progress():
		return {}

	# 保存关卡身份、运行机制和实体；恢复顺序由 restore 统一安排。
	var data := {}
	data["level_id"] = definition.id
	data["economy"] = economy.save()
	data["elapsed_time"] = elapsed_time
	data["achievements"] = battle_achievements.save()
	data["entities"] = _collect_entities()
	data["ui"] = ui.save()

	# 音乐单独保存播放位置，不将播放器节点纳入战场快照。
	var bgm_playback := Global.game.main_music_playback.save_playback_position()
	if not bgm_playback.is_empty():
		data["bgm_playback"] = bgm_playback

	# 已装配规则写入最新状态，未加载规则保留原始数据。
	var rule_data := _retained_rule_data.duplicate(true)
	for rule in rules:
		rule_data[rule.rule_id] = rule.save()
	data["rules"] = rule_data
	return data


func restore(data: Dictionary) -> void:
	# 修改战场前检查实体注册，缺少 Mod 时终止读档。
	if not _can_restore_entities(data["entities"]):
		_quit_to_menu()
		return
	for rule in rules:
		rule.stop()

	# 先恢复纯数据，再创建完整实体树；Rule 最后恢复，2因为它可能查询墓碑等实体。
	economy.restore(data["economy"])
	battle_achievements.restore(data["achievements"])
	economy.refresh_money()
	elapsed_time = data["elapsed_time"]
	board.clear_entities()
	if not _restore_entities(data["entities"]):
		_quit_to_menu()
		return

	# 实体完整就位后恢复规则，允许规则重建跨实体引用。
	var rule_data: Dictionary = data.get("rules", {})
	_retained_rule_data = rule_data.duplicate(true)
	for rule in rules:
		rule.restore(rule_data.get(rule.rule_id, {}))
		_retained_rule_data.erase(rule.rule_id)
	for rule_id in _retained_rule_data:
		push_warning("未加载规则 %s，其存档数据保留但逻辑不运行。" % rule_id)

	# 最后恢复表现层，保持暂停，交由具体关卡选择恢复后的流程。
	ui.restore(data["ui"])
	Global.game.main_music_playback.restore_playback_position(data.get("bgm_playback", {}))



func _collect_entities() -> Array:
	var result: Array = []
	for entity in board.get_all_entities():
		# queue_free() 到帧末才真正离树；这类实体已经完成爆炸或死亡，不能存入存档。
		if entity.is_queued_for_deletion() or entity.entity_id.is_empty():
			continue
		# 花园奖励领取时立即存档，快照不再保留只剩拾取演出的实体。
		if entity is GardenLoot and entity.is_picked_up:
			continue
		# 开场与轮间阵容只是未放置的展示实体，不属于持久化战场。
		if entity is Zombie and not entity.placed:
			continue
		var entry := {
			"entity_id": entity.entity_id,
			"data": entity.save(),
		}
		result.append(entry)
	return result


func _can_restore_entities(entries: Array) -> bool:
	for entry in entries:
		var entity_id: StringName = entry.get("entity_id", StringName())
		if Global.entity_registry.get_definition(entity_id) == null:
			push_error("无法读取关卡存档：缺失实体 %s。" % entity_id)
			return false
	return true

func _restore_entities(entries: Array) -> bool:
	var restored_entities: Array[Entity] = []

	# 入树前先恢复纯数据，跨实体引用延迟到第二阶段处理。
	for entry in entries:
		var entity_id: StringName = entry.get("entity_id", StringName())
		Entity.reserve_persistent_id(int(entry.get("data", {}).get("persistent_id", 0)))
		var entity := Global.entity_registry.create_without_components(entity_id)
		if entity == null:
			push_error("无法读取关卡存档：无法创建实体 %s。" % entity_id)
			return false
		entity.restore(entry.get("data", {}))
		board.add_entity(entity)
		if not entity.is_queued_for_deletion():
			restored_entities.append(entity)

	var restore_context := RestoreContext.new(board, restored_entities)
	for entity in restored_entities:
		entity.run_post_restore(restore_context)
	for entity in restored_entities:
		_flush_animation_trees(entity)
	return true


func _flush_animation_trees(node: Node) -> void:
	if node is AnimationTree and (node as AnimationTree).active:
		(node as AnimationTree).advance(0.0)
	for child in node.get_children():
		_flush_animation_trees(child)

#endregion

#region 运行与导航


## 执行失败演出；失败条件由具体规则决定。
func lose(zombie: Zombie) -> void:
	# 立即封闭战斗入口并删除局内进度，失败演出期间不能继续结算。
	_set_phase(Phase.Losing)
	for rule in rules:
		rule.stop()
	ui.stop()
	Global.game.save_manager.delete(definition.id)
	Global.audio_manager.bgm_player.stream_paused = true
	Global.game.main_music_playback.set_paused(true)
	Global.audio_manager.play_sfx(&"losemusic")
	Global.pause()

	# 演出可以被退出打断，确认本局仍有效后才显示失败菜单。
	await _animate_defeating_zombie(zombie)
	if _is_exiting():
		return
	Global.audio_manager.play_sfx(&"chomp")
	await Global.wait_for(0.5)
	if _is_exiting(): return
	Global.audio_manager.play_sfx(&"chomp")
	await Global.wait_for(0.4)
	if _is_exiting(): return
	await ui.show_defeat_overlay()
	if _is_exiting():
		return
	_set_phase(Phase.Lost)
	complete(&"lose")
	ui.show_defeat_dialog()


## 保留当前镜头，在所在路继续进家；只推进外观和三维投影，不恢复 玩法。
func _animate_defeating_zombie(zombie: Zombie) -> void:
	for child in zombie.get_children():
		if child is Component:
			(child as Component).set_blocked(&"level_lost", true)
			child.process_mode = Node.PROCESS_MODE_DISABLED
	zombie.animation_tree.process_mode = Node.PROCESS_MODE_ALWAYS
	# 进家姿态由关卡演出选择；没有 Walk 的类型保留当前动画。
	var animation_states: Dictionary = zombie.get_script().get_script_constant_map().get("AnimationState", {})
	if animation_states.has("Walk"):
		for property in zombie.get_property_list():
			if property.name == &"animation_state":
				zombie.set(&"animation_state", animation_states["Walk"])
				break
	zombie.animation_tree.advance(0.0)
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var start := position_comp.position_3d
	var tween := board.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(func(progress: float) -> void:
		if not is_instance_valid(zombie):
			return
		position_comp.position_3d = start + Vector3(-progress, 0, 0)
		position_comp.snap_to_ground()
		position_comp.calc_position_2d()
		zombie.modulate.a = 1.0 - progress
	, 0.0, 1.0, 2.0)
	await tween.finished


func _activate_runtime() -> void:
	Global.game.main_music_playback.set_paused(Global.get_tree().paused)
	_activate_rules()


## 启动本局规则；教程关可按进度安排启动时机。
func _activate_rules() -> void:
	for rule in rules:
		rule.start()


func _quit_to_menu(save_progress: bool = false) -> void:
	# 保存必须先于 quit，后者会释放快照依赖的场景。
	if save_progress and can_save_progress():
		Global.game.save_manager.save(definition.id, self)
	quit()
	Global.unpause()
	Global.scene_manager.change_scene("start_menu")


func _restart() -> void:
	# 丢弃本局快照并释放旧实例，再由管理器创建新关卡。
	Global.game.save_manager.delete(definition.id)
	quit()
	Global.unpause()
	Global.game.level_manager.restart_current_level()


func _set_phase(value: Phase) -> void:
	if phase == value:
		return
	phase = value
	phase_changed.emit(phase)

func _is_exiting() -> bool:
	return lifecycle == Lifecycle.Exited

func _update_music(delta: float) -> void:
	if phase != Phase.Playing:
		return
	var count := 0
	var zombies := board.get_entities(&"zombie")
	for node in zombies:
		if node is Zombie and node.placed and node.can_process() and not node.is_queued_for_deletion() and GameplayQuery.is_alive(node):
			var health_comp := Component.get_comp(node, HealthComponent) as HealthComponent
			if health_comp == null or not health_comp.has_method("is_dying") or not health_comp.call("is_dying"):
				node.update_groan(delta, zombies.size())
				if node.faction == Character.Faction.Zombie:
					count += 1
	Global.game.main_music_playback.update_battle(delta, count)

func _update_clock(delta: float) -> void:
	if lifecycle == Lifecycle.Active and phase == Phase.Playing:
		elapsed_time += delta


## 规则回调统一按战斗阶段推进，准备演出使用节点 Tween 或准备步骤。
func add_battle_process_handler(handler: Callable) -> void:
	if not _battle_process_handlers.has(handler):
		_battle_process_handlers.append(handler)


func remove_battle_process_handler(handler: Callable) -> void:
	_battle_process_handlers.erase(handler)


func _update_battle(delta: float) -> void:
	for handler in _battle_process_handlers.duplicate():
		if lifecycle != Lifecycle.Active or phase != Phase.Playing:
			return
		if _battle_process_handlers.has(handler):
			handler.call(delta)
