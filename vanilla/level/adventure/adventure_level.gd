@abstract class_name AdventureLevel extends LawnBattleLevel
## 冒险关卡的基类

const FIRST_PACKET_UPGRADE_DIALOGUE: Array[String] = [
	"嘿！想增加一个额外的植物槽吗？",
	"这将花费你 $%d，但你每关能选7种植物而不是6种！",
	"听起来怎么样？",
]

const SECOND_PACKET_UPGRADE_DIALOGUE: Array[String] = [
	"嘿！想增加个额外的植物槽吗？",
	"这将花费你$%d，但是你每关能选8种植物而不是7种！",
	"听起来怎么样？",
]

const FIRST_PACKET_UPGRADE_SUCCESS_DIALOGUE: Array[String] = [
	"太好了！然后当你攒到$%d，我将给你升级到8个植物槽！",
	"稍等啊…",
]

const SECOND_PACKET_UPGRADE_SUCCESS_DIALOGUE: Array[String] = [
	"好的！",
]

const PACKET_UPGRADE_DECLINED_DIALOGUE: Array[String] = [
	"真TMD扫兴啊，伙计！",
]

# 普通戴夫对话等待玩家推进时使用，不暴露为关卡 玩法 事件。
signal _dave_dialogue_advanced
signal _packet_upgrade_decided(accepted: bool)

## 本关的静态信息
var adventure_definition: AdventureLevelDefinition:
	get:
		return definition as AdventureLevelDefinition

# 普通冒险战斗共享的奖励状态。各关决定何时启用监视，以及生成哪一种奖励。
var _all_waves_spawned := false

var _reward_spawned := false
var _reward_claimed := false
var _end_level_money_settled := false
var _last_zombie_position := Vector2.ZERO
var _reward_drop_callback: Callable
var _adventure_crazy_dave: CrazyDave
var _packet_upgrade_dialog: Dialog


## 冒险关用区域与小关编号呈现底部标题。
func get_level_title() -> String:
	return "关卡 %s" % adventure_definition.get_display_name()


## 启动本关完整控制流，由具体关卡实现。
func start() -> void:
	if lifecycle != Lifecycle.Created:
		return
	set_lifecycle(Lifecycle.Active)
	var save_data := _initial_save
	_initial_save = {}
	if save_data.is_empty():
		await run()
		return
	var field := await open_battle_field(adventure_definition.battle_config)
	if field == null:
		return
	_setup(field, adventure_definition.battle_config)
	Global.pause()
	restore(save_data["level"])
	if _is_exiting():
		return
	if not await ui.show_continue_dialog():
		_quit_to_menu(false)
		return
	if _reward_spawned:
		_set_phase(Phase.RewardPending)
		if has_method("_on_reward_picked_up"):
			for entity in board.get_entities(&"collectible"):
				if entity is DroppedAward and not entity.is_picked_up:
					entity.picked_up.connect(Callable(self, "_on_reward_picked_up"), CONNECT_ONE_SHOT)
	else:
		_set_phase(Phase.Playing)
		_activate_runtime()
		_resume_battle()
	Global.unpause()


## 选卡与开场演出尚未建立完整战斗状态，不生成续玩快照。
func can_save_progress() -> bool:
	return super.can_save_progress() and phase in [Phase.Playing, Phase.RewardPending]


func save() -> Dictionary:
	var data := super.save()
	if data.is_empty():
		return data
	data.merge({
		"level_number": adventure_definition.level_number,
		"all_waves_spawned": _all_waves_spawned,
		"reward_spawned": _reward_spawned,
		"reward_claimed": _reward_claimed,
		"end_level_money_settled": _end_level_money_settled,
		"last_zombie_position": _last_zombie_position,
	})
	if _more_sun_reminder_at >= 0.0:
		data["more_sun_reminder_at"] = _more_sun_reminder_at
		data["more_sun_followup_shown"] = _more_sun_followup_shown
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	if _is_exiting():
		return
	_all_waves_spawned = bool(data.get("all_waves_spawned", false))
	_reward_spawned = bool(data.get("reward_spawned", false))
	_reward_claimed = bool(data.get("reward_claimed", false))
	_end_level_money_settled = bool(data.get("end_level_money_settled", false))
	_last_zombie_position = data.get("last_zombie_position", Vector2.ZERO)
	_more_sun_reminder_at = float(data.get("more_sun_reminder_at", -1.0))
	_more_sun_followup_shown = bool(data.get("more_sun_followup_shown", false))
	if _more_sun_reminder_at >= 0.0:
		_more_sun_profiles[Global.game.player_manager.current_profile.profile_id] = true


@abstract func run() -> void

## 初始化本关配置的规则，但不开始推进规则计时。
func initialize_adventure_rules() -> void:
	for rule in rules:
		rule.initialize()

## 播放开场预览，将镜头停在僵尸阵容处
func begin_zombie_preview() -> void:
	await _show_packet_upgrade_offer()
	if _is_exiting():
		return
	if config.card_supply == LawnBattleConfig.CardSupply.SeedBank:
		Global.game.main_music_playback.ensure_bgm(&"choose_your_seeds")
	_set_phase(Phase.Preview)
	ui.show_location_title(config.location_title)
	zombie_preview.show()
	await wait_for(1.5)
	if _is_exiting():
		return
	await board.camera.move_to_zombie(2.0)


## 从僵尸阵容处移回草坪，并清除只用于展示的实体
func finish_zombie_preview() -> void:
	await wait_for(0.5)
	if _is_exiting():
		return
	await board.camera.move_back(1.5)
	if _is_exiting():
		return
	zombie_preview.clear()


## 打开自由选卡，并在选择结束后返回草坪。
func choose_seed_cards(confirmation_validator := Callable()) -> void:
	await wait_for(0.5)
	if _is_exiting():
		return
	_set_phase(Phase.SeedSelection)
	ui.show_seed_selection(get_unlocked_seed_ids(), confirmation_validator)
	if not (await ui.choose_seed_finished):
		return
	if _is_exiting():
		return
	await return_from_seed_selection()
	if _is_exiting():
		return
	zombie_preview.clear()


## 播放不携带道具的标准戴夫对话，并等待玩家逐句推进。
##
## 需要在特定台词展示道具或改变场景的关卡仍可实现自己的对话控制流。
func show_crazy_dave_dialogue(lines: Array[String], continuation := Callable(), dialogue_parent: Node = null) -> void:
	if _is_exiting() or lines.is_empty():
		return
	Global.game.main_music_playback.ensure_bgm(&"crazy_dave")
	_adventure_crazy_dave = Global.entity_registry.create(&"crazy_dave") as CrazyDave
	(dialogue_parent if dialogue_parent != null else board).add_child(_adventure_crazy_dave)
	_adventure_crazy_dave.enter()
	await _adventure_crazy_dave.entered
	if _is_exiting():
		return
	add_input_handler(_on_dave_dialogue_input)
	for index in lines.size():
		_adventure_crazy_dave.talk(lines[index])
		if continuation.is_valid() and index == lines.size() - 1:
			break
		await _dave_dialogue_advanced
		if _is_exiting():
			break
	remove_input_handler(_on_dave_dialogue_input)
	if _is_exiting():
		return
	if continuation.is_valid():
		await continuation.call()
		if _is_exiting():
			return
	_adventure_crazy_dave.clear_message()
	_adventure_crazy_dave.leave()
	await _adventure_crazy_dave.left
	if _is_exiting():
		return
	_adventure_crazy_dave.queue_free()
	_adventure_crazy_dave = null


## 开始普通阳光经济战斗。关卡可在调用前后插入自己的教程与演出。
func begin_sun_bank_battle(show_shovel: bool = true, show_coin_bank: bool = false) -> void:
	Global.game.main_music_playback.ensure_bgm(config.bgm_name)
	ui.initialize_card_cooldowns()
	_set_phase(Phase.Playing)
	ui.enter_game(show_shovel, show_coin_bank)
	economy.set_sun(config.initial_sun)
	_activate_runtime()


## 返回场上指定种类的植物数量，供教程目标使用。
func count_plants(plant_id: StringName) -> int:
	var result := 0
	for plant in board.get_entities(&"plant"):
		if plant.entity_id == plant_id:
			result += 1
	return result


# 供仍在展开草皮的早期关卡绑定到 planting.blockers。
func _is_cell_outside_rows(_plant_id: StringName, grid_coord: Vector2i,
		active_rows: Array[int]) -> bool:
	return grid_coord.y not in active_rows


# 供仍在展开草皮的早期关卡绑定到 waves.row_filters。
func _filter_spawn_rows(_zombie_id: StringName, _wave: int,
		available_rows: Array[int], active_rows: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for row in available_rows:
		if row in active_rows:
			result.append(row)
	return result


## 开始监视“所有波次生成完毕且敌对僵尸清空”的标准奖励条件。
##
## 达成后调用 drop_callback。教程关和小游戏可以选择完全不使用此入口。
func start_standard_reward_monitor(drop_callback: Callable) -> void:
	var waves := get_rule(&"vanilla:waves") as WaveRule
	_reward_drop_callback = drop_callback
	if not waves.all_waves_spawned.is_connected(_on_all_waves_spawned):
		waves.all_waves_spawned.connect(_on_all_waves_spawned)
	add_process_handler(_update_standard_reward)


## 创建并抛出配置中的植物卡奖励。
func drop_card_reward() -> DroppedAwardCard:
	var reward := adventure_definition.reward as PlantCardRewardDefinition
	var dropped := Global.entity_registry.create(
		reward.drop_entity_id, &"classic",
	) as DroppedAwardCard
	dropped.setup(reward.card_id)
	board.add_entity(dropped)
	(Component.require_comp(
		dropped, DroppedItemMovementComponent,
	) as DroppedItemMovementComponent).create_from_drop(_last_zombie_position)
	return dropped


## 创建并抛出配置中的僵尸便签奖励。
func drop_note_reward() -> DroppedNote:
	var reward := adventure_definition.reward
	var dropped := Global.entity_registry.create(
		reward.drop_entity_id, &"classic",
	) as DroppedNote
	if dropped == null:
		push_error("%s: 无法创建僵尸便签 '%s'。" % [
			get_script().get_global_name(), reward.reward_id,
		])
		return null
	board.add_entity(dropped)
	(Component.require_comp(
		dropped, DroppedItemMovementComponent,
	) as DroppedItemMovementComponent).create_from_drop(_last_zombie_position)
	return dropped


## 将一次奖励领取标记为已处理；重复回调返回 false。
func claim_level_reward() -> bool:
	if _reward_claimed:
		return false
	_reward_claimed = true
	Global.audio_manager.bgm_player.stop()
	Global.game.main_music_playback.stop_battle()
	Global.audio_manager.play_sfx(&"final_fanfare" if adventure_definition.level_number == 50 else &"winmusic")
	return true


## 停止战斗并显示奖励详情，然后提交下一关。
##
## 植物卡会先播放拾取放大；便签等立即转场的奖励可传入零等待并关闭亮光音效。
func show_reward_and_continue(next_level_number: int, pickup_wait := 3.0,
		play_lightfill := true, lightfill_wait := 1.0) -> void:
	for rule in rules:
		rule.stop()
	ui.stop()
	# 钱币结算与拾取演出同时推进，不在演出之后串行等待小推车。
	_settle_end_level_money()
	if pickup_wait > 0.0:
		await wait_for(pickup_wait)
		if _is_exiting():
			return
	if play_lightfill:
		Global.audio_manager.play_sfx(&"lightfill")
		if lightfill_wait > 0.0:
			await wait_for(lightfill_wait)
			if _is_exiting():
				return
	var fade := Global.ui_manager.open_panel(&"screen_fade", {
		"color": adventure_definition.reward.get_transition_color(),
		"duration": 2.0,
	}) as ScreenFade
	await fade.covered
	# 自定义地图若有更多小推车，白屏后仍等待入账完成，再释放原战场。
	while not _end_level_money_settled and not _is_exiting():
		await Global.get_tree().process_frame
	if _is_exiting():
		Global.ui_manager.close_panel_instance(fade)
		return
	# 奖励详情仍属于本关；只切换呈现场景，不结束关卡生命周期。
	var reward_scene_id := &"zombie_note_reward" \
			if adventure_definition.reward is ZombieNoteRewardDefinition \
			else &"adventure_reward"
	_set_phase(Phase.RewardPresentation)
	board.process_mode = Node.PROCESS_MODE_DISABLED
	var reward_screen := Global.scene_manager.change_scene_with_data(reward_scene_id, {
		"reward": adventure_definition.reward,
		"level": self,
	}) as AdventureRewardScene
	if reward_screen == null:
		Global.ui_manager.close_panel_instance(fade)
		complete(&"quit")
		quit()
		return
	# 原场景由 SceneManager 释放，关卡实例继续负责奖励确认和后续结算。
	board = null
	Global.ui_manager.close_panel_instance(fade)
	var return_to_menu: bool = await reward_screen.continued
	if _is_exiting():
		return
	if Global.game.level != self or Global.get_scene_root() != reward_screen:
		return
	if return_to_menu:
		_commit_adventure_progress(next_level_number)
		quit()
		Global.scene_manager.change_scene(&"start_menu")
	else:
		_continue_after_reward(next_level_number)


## 奖励页关闭后的去向
func _continue_after_reward(next_level_number: int) -> void:
	complete_and_continue(next_level_number)


func _on_all_waves_spawned() -> void:
	_all_waves_spawned = true


func _on_dave_dialogue_input(event: InputEvent) -> void:
	var should_advance: bool = event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	should_advance = should_advance or (event is InputEventKey and event.pressed \
			and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER])
	if not should_advance:
		return
	board.get_viewport().set_input_as_handled()
	_dave_dialogue_advanced.emit()


# 只把敌对阵营算作尚未清除的僵尸；魅惑僵尸不会阻止通关。
func _update_standard_reward(_delta: float) -> void:
	if phase != Phase.Playing:
		return
	var has_enemies := false
	for entity in board.get_entities(&"zombie"):
		if not entity is Zombie or (entity as Zombie).faction != Character.Faction.Zombie:
			continue
		# 死亡动画和尸体淡出仍会暂时保留节点；Zombie 本体的生命周期字段
		# 是通关判断的权威来源，关卡不反向读取具体生命组件实现。
		if GameplayQuery.is_alive((entity as Zombie)):
			has_enemies = true
			_last_zombie_position = entity.global_position
	if not _all_waves_spawned or has_enemies or _reward_spawned:
		return
	complete(&"win")

# 原版从 2-1 开始在结算时自动收取场上钱币，并依次把未触发的小推车
# 兑换成金币。货币直接由 BattleEconomy 入账，生成的钱币只负责表现。
func _settle_end_level_money() -> void:
	if _end_level_money_settled:
		return
	if adventure_definition.level_number < 11:
		_end_level_money_settled = true
		return
	for entity in board.get_entities(&"collectible"):
		if entity is GardenLoot and not entity.is_queued_for_deletion():
			entity.collect()
		var existing_coin := entity as CurrencyCollectible
		if existing_coin and not existing_coin.is_collected:
			existing_coin.collect()
	var unused_mowers: Array[Entity] = []
	for entity in board.get_entities(&"board_object"):
		if entity.is_queued_for_deletion():
			continue
		# 三种末端防线为独立实体类型，未触发时使用同一套金币兑换流程。
		if (entity is LawnMower and not (entity as LawnMower).activated) \
				or (entity is PoolCleaner and not (entity as PoolCleaner).activated) \
				or (entity is RoofCleaner and not (entity as RoofCleaner).activated):
			unused_mowers.append(entity)
	var mower_pitch := clampi(6 - unused_mowers.size(), 0, 6)
	for mower in unused_mowers:
		if not is_instance_valid(mower) or mower.is_queued_for_deletion():
			continue
		var mower_coin := Global.entity_registry.create(&"coin_gold", &"classic") \
				as CurrencyCollectible
		if mower_coin == null:
			continue
		board.add_entity(mower_coin)
		(Component.require_comp(mower_coin, CurrencyMovementComponent) \
				as CurrencyMovementComponent).create_from_drop(mower.global_position)
		Global.audio_manager.play_sfx(&"points", float(mower_pitch))
		mower_pitch = mini(mower_pitch + 1, 6)
		mower.queue_free()
		mower_coin.collect()
		await wait_for(0.4)
		if _is_exiting():
			return
	_end_level_money_settled = true


## 清理标准奖励监视，再交给战场层关闭其他运行时系统。
func quit() -> void:
	remove_process_handler(_update_standard_reward)
	remove_input_handler(_on_dave_dialogue_input)
	_reward_drop_callback = Callable()
	if is_instance_valid(_packet_upgrade_dialog):
		Global.ui_manager.close_panel_instance(_packet_upgrade_dialog)
	_packet_upgrade_dialog = null
	super.quit()
	_packet_upgrade_decided.emit(false)
	# 先标记退出再唤醒对话，协程只执行取消分支，不推进后续台词。
	_dave_dialogue_advanced.emit()
	_adventure_crazy_dave = null


## 提交本关奖励和冒险进度，并进入下一关；下一关尚未注册时返回主菜单。
func complete_and_continue(next_level_number: int) -> void:
	_commit_adventure_progress(next_level_number)
	quit()
	var next_definition := Global.game.adventure_manager.get_definition(next_level_number)
	if next_definition == null:
		Global.scene_manager.change_scene(&"start_menu")
		return
	Global.game.level_manager.enter_level(next_definition.id)


## 提交奖励和下一关编号，但不决定随后打开哪个场景。
func _commit_adventure_progress(next_level_number: int) -> void:
	var profile := Global.game.player_manager.current_profile
	profile.adventure_level = maxi(profile.adventure_level, next_level_number)
	if adventure_definition.reward != null and not adventure_definition.reward.reward_id.is_empty():
		profile.unlocks[adventure_definition.reward.reward_id] = true
	var save_error := Global.game.player_manager.save_current_profile()
	if save_error != OK:
		push_warning("AdventureLevel: 保存冒险进度失败，错误码 %d。" % save_error)

	super.complete(&"win")

static var _more_sun_profiles: Dictionary[StringName, bool] = {}
var _more_sun_reminder_at := -1.0
var _more_sun_followup_shown := false

## 首次冒险第 5 波开始后，提醒仍未种满三棵向日葵的玩家。
func guide_sunflower_planting(minimum_wave: int) -> bool:
	var profile := Global.game.player_manager.current_profile
	if not profile.is_first_adventure():
		return true
	if phase != Phase.Playing:
		return false
	var count := count_plants(&"sunflower")
	var waves := get_rule(&"vanilla:waves") as WaveRule
	if waves.current_wave < minimum_wave:
		return false
	var bank := Global.ui_manager.get_panel(&"seed_bank") as SeedBank
	if bank == null or bank.cards.size() <= 1 or bank.cards[1] == null:
		return false
	var card := bank.cards[1]
	if card.card_id != &"sunflower":
		return false
	if _more_sun_reminder_at < 0.0:
		if _more_sun_profiles.has(profile.profile_id):
			return true
		if count >= 3 or not card.enabled:
			return false
		_more_sun_profiles[profile.profile_id] = true
		_more_sun_reminder_at = elapsed_time + 5.0
		ui.clear_message()
		Global.ui_manager.open_panel(&"tutorial_message", {"text": "请至少种下三棵向日葵！", "duration": 5.0})

	if count < 3 and card.enabled:
		ui.show_card_tutorial_arrow(1)
	else:
		ui.hide_card_tutorial_arrow(1)
	if not _more_sun_followup_shown and (count >= 3 or elapsed_time >= _more_sun_reminder_at):
		_more_sun_followup_shown = true
		ui.clear_message()
		Global.ui_manager.open_panel(&"tutorial_message", {
			"text": "种植向日葵，提高你在僵尸进攻下的生存几率！",
			"duration": 5.0,
		})
	return count >= 3

## 胜利先进入本关奖励流程；最终结果在奖励页确认并退出后提交。
func complete(result: StringName) -> void:
	if result != &"win" or lifecycle == Lifecycle.Exited:
		super.complete(result)
		return
	if not completion_result.is_empty() or _reward_spawned or phase != Phase.Playing:
		return
	Global.unpause()
	resume()
	remove_process_handler(_update_standard_reward)
	for rule in rules:
		rule.stop()
	if _last_zombie_position == Vector2.ZERO:
		_last_zombie_position = board.coord_grid_to_2d(board.get_grid_columns() - 2, board.get_grid_rows() / 2)
	for entity in board.get_entities(&"zombie"):
		# 已进入死亡演出的僵尸继续播完，仍在活动的僵尸停止战斗。
		if entity is Zombie and (not GameplayQuery.is_alive(entity) or GameplayQuery.is_dying(entity)):
			continue
		entity.exit_context()
		entity.process_mode = Node.PROCESS_MODE_DISABLED
	_all_waves_spawned = true
	_begin_victory_reward()


## 普通关使用显式登记的奖励生成器，特殊玩法覆写此入口。
func _begin_victory_reward() -> void:
	if not _reward_drop_callback.is_valid():
		push_error("冒险关未配置胜利奖励入口。")
		return
	_reward_spawned = true
	_set_phase(Phase.RewardPending)
	battle_achievements.check_victory()
	_reward_drop_callback.call()


func _setup(battle_board: Board, settings: LawnBattleConfig) -> void:
	var battle_config := settings.duplicate(true) as LawnBattleConfig
	var first_adventure := Global.game.player_manager.current_profile.is_first_adventure()
	for index in battle_config.rules.size():
		var settings_config := battle_config.rules[index] as ZombieLootRuleConfig
		if settings_config == null:
			continue
		var loot_config := settings_config.duplicate() as ZombieLootRuleConfig
		loot_config.enabled = loot_config.enabled and (not first_adventure or adventure_definition.level_number >= 11)
		battle_config.rules[index] = loot_config
	super._setup(battle_board, battle_config)
	if _is_exiting():
		return
	for rule in rules:
		if rule is MinigamesPresentLootRule:
			rule.present_dropped.connect(_bind_mode_unlock_present.bind(rule.mode_id))


## 恢复具体玩法的结算监视；特殊关可补充自身运行入口。
func _resume_battle() -> void:
	if get_rule(&"vanilla:waves") != null:
		start_standard_reward_monitor(Callable(self, "_spawn_level_reward"))

## 返回本次开场的推销档位；不符合条件时不打断关卡。
func get_packet_upgrade_offer(profile: PlayerProfile, number: int, cost: int) -> int:
	if not profile.is_first_adventure() or profile.packet_upgrade_declines >= 2 or profile.coins < cost:
		return -1
	var owned := int(profile.unlocks.get(&"packet_upgrade", 0))
	if owned == 0 and number >= 13 and number <= 24 and number not in [15, 20, 21]:
		return 0
	if owned == 1 and number >= 16 and number <= 24 and number not in [20, 21]:
		return 1
	return -1

func _show_packet_upgrade_offer() -> void:
	var logic := StoreLogic.new(Global.game.player_manager, Global.game.store_manager)
	var item := logic.store_manager.get_item(&"packet_upgrade")
	var tier := get_packet_upgrade_offer(Global.game.player_manager.current_profile,
		adventure_definition.level_number, logic.get_cost(item))
	if tier < 0:
		return
	var dialogue := FIRST_PACKET_UPGRADE_DIALOGUE if tier == 0 else SECOND_PACKET_UPGRADE_DIALOGUE
	var lines := _format_packet_dialogue(dialogue, logic.get_cost(item))
	await show_crazy_dave_dialogue(lines, _finish_packet_upgrade_offer.bind(tier, logic))

func _finish_packet_upgrade_offer(tier: int, logic: StoreLogic) -> void:
	var item := logic.store_manager.get_item(&"packet_upgrade")
	var cost := logic.get_cost(item)
	var coin_bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	if coin_bank == null:
		coin_bank = Global.ui_manager.open_panel(&"coin_bank", {
			"persistent": false, "display_duration": 10.0,
		}) as CoinBank
	if coin_bank != null:
		coin_bank.show_amount(logic.get_balance())
	_packet_upgrade_dialog = Global.ui_manager.open_panel(&"dialog", {
		"title": "$%d" % cost,
		"content": "升级到 %d 个植物槽？" % (7 + tier),
		"button_count": 2,
		"button_text": ["是", "否"],
	}) as Dialog
	if _packet_upgrade_dialog == null:
		return
	_packet_upgrade_dialog.left_button_pressed.connect(_packet_upgrade_decided.emit.bind(true), CONNECT_ONE_SHOT)
	_packet_upgrade_dialog.right_button_pressed.connect(_packet_upgrade_decided.emit.bind(false), CONNECT_ONE_SHOT)
	var accepted: bool = await _packet_upgrade_decided
	if _is_exiting():
		return
	Global.ui_manager.close_panel_instance(_packet_upgrade_dialog)
	_packet_upgrade_dialog = null
	var reply: Array[String] = []
	if accepted:
		if logic.purchase(&"packet_upgrade") != StoreLogic.PurchaseResult.Success:
			push_error("冒险种子槽升级购买失败，未推进成功对白。")
			return
		if coin_bank != null:
			coin_bank.show_amount(logic.get_balance())
		var dialogue := FIRST_PACKET_UPGRADE_SUCCESS_DIALOGUE if tier == 0 else SECOND_PACKET_UPGRADE_SUCCESS_DIALOGUE
		reply = _format_packet_dialogue(dialogue, logic.get_cost(item))
	else:
		var profile := Global.game.player_manager.current_profile
		var previous := profile.packet_upgrade_declines
		profile.packet_upgrade_declines += 1
		if Global.game.player_manager.save_current_profile() != OK:
			profile.packet_upgrade_declines = previous
			push_error("种子槽推销答复保存失败，已回退。")
		reply.assign(PACKET_UPGRADE_DECLINED_DIALOGUE)
	add_input_handler(_on_dave_dialogue_input)
	for line in reply:
		_adventure_crazy_dave.talk(line)
		await _dave_dialogue_advanced
		if _is_exiting():
			break
	remove_input_handler(_on_dave_dialogue_input)

func _format_packet_dialogue(dialogue: Array[String], cost: int) -> Array[String]:
	var lines: Array[String] = []
	for line in dialogue:
		lines.append(line % cost if line.contains("%d") else line)
	return lines


func _bind_mode_unlock_present(present: ModeUnlockPresent, mode_id: StringName) -> void:
	var callback := _on_mode_unlock_present_picked_up.bind(present, mode_id)
	if not present.picked_up.is_connected(callback):
		present.set_pickup_hint_visible(true)
		present.picked_up.connect(callback, CONNECT_ONE_SHOT)

func _on_mode_unlock_present_picked_up(present: ModeUnlockPresent, mode_id: StringName) -> void:
	var profile := Global.game.player_manager.current_profile
	profile.unlocks[mode_id] = true
	var save_error := Global.game.player_manager.save_current_profile()
	if save_error != OK:
		push_warning("AdventureLevel: 保存模式 %s 解锁失败，错误码 %d。" % [mode_id, save_error])
	var effect := Global.entity_registry.create(&"present_pickup", &"classic") as Node2D
	board.add_effect(effect, present.global_position)
	var viewport := present.get_viewport()
	var visible_rect := viewport.get_visible_rect()
	var screen_target := Vector2(visible_rect.position.x + 75.0, visible_rect.end.y - 73.0)
	var world_target := viewport.get_canvas_transform().affine_inverse() * screen_target
	var tween := present.create_tween()
	tween.tween_property(present, "global_position", world_target, 0.8) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tween.finished
	if not is_instance_valid(present) or _is_exiting():
		return
	var advice_duration := 5.0
	Global.ui_manager.close_panel(&"tutorial_message")
	Global.ui_manager.open_panel(&"tutorial_message", {
		"text": "解谜模式解锁！ 可从主菜单中进入该模式！" if mode_id == &"puzzle" else "迷你游戏解锁！ 可从主菜单中进入该模式！",
		"persistent": false,
		"duration": advice_duration,
	})
	var timer := Global.get_tree().create_timer(advice_duration, false)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(present):
			present.queue_free()
	, CONNECT_ONE_SHOT)
