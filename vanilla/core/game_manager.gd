class_name GameManager extends RefCounted
## 游戏的全局管理类，通过 [code]Global.game[/code] 访问其单例

## 状态管理器
var status_manager: StatusManager

## 关卡机制管理器
var rule_registry: LawnBattleRuleRegistry

## 开场阵容的展示顺序，与波次预算独立。
var zombie_preview_order: Dictionary[StringName, int] = {}

## 卡片管理器
var card_manager: CardManager

## 图鉴内容注册表；页面和 Mod 通过它交换数据，不相互依赖具体实现。
var almanac_manager: AlmanacManager

## 全局商品目录；原版与 Mod 共用注册入口，商店界面只读取此实例。
var store_manager := StoreManager.new()

## 永久内容的解锁目录，包含单项完全解锁值。
var unlock_manager := UnlockManager.new()

## 跨花园场景的共享控制器，当前视图退出时不销毁。
var zen_garden := ZenGardenController.new()

## 关卡管理器
var level_manager: LevelManager = LevelManager.new()

## 冒险关卡目录；只保存编号与最外层 AdventureLevel 定义。
var adventure_manager: AdventureManager
var survival_manager: SurvivalManager

## 存档管理器
var save_manager: SaveManager

## 原版及其他 Mod 使用的分范围持久化入口。
var storage: Storage
## 玩家身份和长期进度管理，与局内快照相互独立。
var player_manager: PlayerManager

## 成就定义与当前玩家的达成管理。
var achievement_manager: AchievementManager
## 原版趣味模式和控制台入口，不保存为玩家长期状态。
signal mustache_changed(enabled: bool)

var mustache_enabled := false

## 原声带播放控制
var main_music_playback: MainMusicPlayback

## 当前活跃的关卡实例
var level: Level:
	get:
		return level_manager.current_level if level_manager != null else null

## 当前草坪战斗上下文；独立玩法关卡返回空值。
var battle: LawnBattleLevel:
	get:
		return level as LawnBattleLevel

## GameManager 的唯一初始化入口。注册顺序属于内部契约，调用方不应逐步装配。
func initialize() -> void:
	storage = Storage.new()

	_register_components_and_statuses()
	_register_rules()
	_register_entities()
	_register_cards()
	_register_almanac()
	_register_store()
	_register_levels()
	_register_unlock_items()
	_create_save_manager()
	_create_player_manager()
	_register_achievements()
	check_profile_achievements(player_manager.current_profile)
	player_manager.profile_changed.connect(_refresh_profile_achievements)
	_register_commands()

	_create_audio_playback()

## 根据已有长期档案补查成就。
func check_profile_achievements(profile: PlayerProfile) -> void:
	if profile.finished_adventure_count > 0:
		achievement_manager.unlock(&"vanilla:home_lawn_security")
	if profile.tree_height >= 100:
		achievement_manager.unlock(&"vanilla:towering_wisdom")
	var all_plants := true
	for id in [&"gatling_pea", &"twin_sunflower", &"gloom_shroom", &"cattail", &"spikerock", &"gold_magnet", &"winter_melon", &"cob_cannon", &"imitater"]:
		if not profile.unlocks.has(id):
			all_plants = false
			break
	if all_plants:
		achievement_manager.unlock(&"vanilla:morticulturalist")
	for id in [&"survival_day_endless", &"survival_night_endless", &"survival_pool_endless", &"survival_fog_endless", &"survival_roof_endless"]:
		if profile.survival_records.get(id, 0) >= 20:
			achievement_manager.unlock(&"vanilla:immortal")
			break

func _refresh_profile_achievements() -> void:
	check_profile_achievements(player_manager.current_profile)

func _register_commands() -> void:
	Global.command_manager.register_command(
		&"vanilla", &"mustache", _mustache_command,
		"切换僵尸胡须模式", "mustache",
	)
	Global.command_manager.register_command(
		&"vanilla", &"win", _win_command,
		"以胜利结果完成当前关卡", "win",
	)
	Global.command_manager.register_command(
		&"global", &"level", _level_command,
		"直接进入指定的已注册关卡", "level <level_id>", _complete_level_command,
	)
	Global.command_manager.register_command(
		&"global", &"garden", _garden_command,
		"进入温室或添加指定植物盆栽", "garden | garden add <plant_id>", _complete_garden_command,
	)
	Global.command_manager.register_command(
		&"global", &"credits", _credits_command,
		"直接进入胜利MV场景", "credits",
	)

## 无参数命令：非法输入不改变模式，也不触发成就。
func _mustache_command(positional: Array, options: Dictionary) -> Variant:
	if not positional.is_empty() or not options.is_empty():
		return {"error": "用法：mustache（不接受参数）"}
	mustache_enabled = not mustache_enabled
	mustache_changed.emit(mustache_enabled)
	if mustache_enabled:
		achievement_manager.unlock(&"vanilla:mustache_mode")
	return "胡须模式已开启" if mustache_enabled else "胡须模式已关闭"


## 通用测试入口，独立关卡和草坪战斗共用 Level 的完成契约。
func _win_command(positional: Array, options: Dictionary) -> Variant:
	if not positional.is_empty() or not options.is_empty():
		return {"error": "用法：win（不接受参数）"}
	var current := level
	if current == null:
		return {"error": "当前没有运行中的关卡"}
	current.complete(&"win")
	return "已向当前关卡提交胜利结果"

func _register_components_and_statuses() -> void:
	Global.component_registry.register_component("vanilla:zombie_drop", ZombieDropComponent)
	Global.component_registry.register_component("vanilla:balloon_zombie_drop_component", BalloonZombieDropComponent)
	Global.component_registry.register_component("vanilla:bobsled_zombie_drop_component", BobsledZombieDropComponent)
	Global.component_registry.register_component("vanilla:dancer_drop_component", DancerDropComponent)
	Global.component_registry.register_component("vanilla:digger_zombie_drop_component", DiggerZombieDropComponent)
	Global.component_registry.register_component("vanilla:dolphin_rider_zombie_drop_component", DolphinRiderZombieDropComponent)
	Global.component_registry.register_component("vanilla:flag_zombie_drop_component", FlagZombieDropComponent)
	Global.component_registry.register_component("vanilla:football_zombie_drop_component", FootballZombieDropComponent)
	Global.component_registry.register_component("vanilla:imp_drop_component", ImpDropComponent)
	Global.component_registry.register_component("vanilla:jack_in_the_box_zombie_drop_component", JackInTheBoxZombieDropComponent)
	Global.component_registry.register_component("vanilla:ladder_zombie_drop_component", LadderZombieDropComponent)
	Global.component_registry.register_component("vanilla:newspaper_zombie_drop_component", NewspaperZombieDropComponent)
	Global.component_registry.register_component("vanilla:normal_zombie_drop_component", NormalZombieDropComponent)
	Global.component_registry.register_component("vanilla:screen_door_zombie_drop_component", ScreenDoorZombieDropComponent)
	Global.component_registry.register_component("vanilla:pogo_zombie_drop_component", PogoZombieDropComponent)
	Global.component_registry.register_component("vanilla:pole_vaulting_zombie_drop_component", PoleVaultingZombieDropComponent)
	Global.component_registry.register_component("vanilla:snorkel_zombie_drop_component", SnorkelZombieDropComponent)
	Global.component_registry.register_component("vanilla:zombie_yeti_drop_component", ZombieYetiDropComponent)
	Global.component_registry.register_component(&"vanilla:dropped_award_movement", DroppedAwardMovementComponent)
	Global.component_registry.register_component(&"vanilla:dropped_card_movement", DroppedCardMovementComponent)
	Global.component_registry.register_component(&"vanilla:dropped_item_movement", DroppedItemMovementComponent)
	Global.component_registry.register_component(&"vanilla:rake", RakeComponent)
	Global.component_registry.register_component(&"vanilla:grid_occupancy", GridOccupancyComponent)
	Global.component_registry.register_component(&"vanilla:plant_support", PlantSupportComponent)
	Global.component_registry.register_component(&"vanilla:planting_surface_requirement", PlantingSurfaceRequirementComponent)
	Global.component_registry.register_component(&"vanilla:plant_upgrade_requirement", PlantUpgradeRequirementComponent)
	Global.component_registry.register_component(&"vanilla:coffee_bean_planting_requirement", CoffeeBeanPlantingRequirementComponent)
	Global.component_registry.register_component(&"vanilla:imitater", ImitaterComponent)
	status_manager = StatusManager.new()
	status_manager.register_status(&"vanilla:chilled", ChilledStatus, {"duration": 10.0})
	status_manager.register_status(&"vanilla:mind_controlled", MindControlledStatus, {"duration": -1.0})
	status_manager.register_status(&"vanilla:frozen", FrozenStatus, {"duration": 5.0})
	status_manager.register_status(&"vanilla:buttered", ButteredStatus, {"duration": 4.0})


	Global.component_registry.register_component("vanilla:status", StatusComponent)
	Global.component_registry.register_component("vanilla:zombie_status", ZombieStatusComponent)
	Global.component_registry.register_component("vanilla:balloon_zombie_status", BalloonZombieStatusComponent)
	Global.component_registry.register_component("vanilla:bobsled_zombie_status", BobsledZombieStatusComponent)
	Global.component_registry.register_component("vanilla:bungee_zombie_status", BungeeZombieStatusComponent)
	Global.component_registry.register_component("vanilla:digger_zombie_status", DiggerZombieStatusComponent)
	Global.component_registry.register_component("vanilla:dolphin_rider_zombie_status", DolphinRiderZombieStatusComponent)
	Global.component_registry.register_component("vanilla:imp_status", ImpStatusComponent)
	Global.component_registry.register_component("vanilla:jack_in_the_box_zombie_status", JackInTheBoxZombieStatusComponent)
	Global.component_registry.register_component("vanilla:pogo_zombie_status", PogoZombieStatusComponent)
	Global.component_registry.register_component("vanilla:pole_vaulting_zombie_status", PoleVaultingZombieStatusComponent)
	Global.component_registry.register_component("vanilla:snorkel_zombie_status", SnorkelZombieStatusComponent)
	Global.component_registry.register_component("vanilla:zomboni_status", ZomboniStatusComponent)
	Global.component_registry.register_component("vanilla:bungee_health", BungeeZombieHealthComponent)
	Global.component_registry.register_component("vanilla:position_3d", Position3DComponent)
	Global.component_registry.register_component("vanilla:fog_light", FogLightComponent)
	Global.component_registry.register_component("vanilla:garden", GardenComponent)
	Global.component_registry.register_component(&"vanilla:cattail_support", CattailSupportComponent)
	Global.component_registry.register_component("vanilla:box_geometry", BoxGeometryComponent)
	Global.component_registry.register_component("vanilla:sphere_geometry", SphereGeometryComponent)
	Global.component_registry.register_component("vanilla:fly_movement", FlyMovementComponent)
	Global.component_registry.register_component("vanilla:lobbed_movement", LobbedMovementComponent)
	Global.component_registry.register_component("vanilla:corn_cob_movement", CornCobMovementComponent)
	Global.component_registry.register_component("vanilla:currency_movement", CurrencyMovementComponent)
	Global.component_registry.register_component("vanilla:mode_unlock_present_movement", ModeUnlockPresentMovementComponent)
	Global.component_registry.register_component("vanilla:health", HealthComponent)
	Global.component_registry.register_component("vanilla:plant_health", PlantHealthComponent)
	Global.component_registry.register_component("vanilla:blink", BlinkComponent)
	Global.component_registry.register_component("vanilla:wallnut_health", WallnutHealthComponent)
	Global.component_registry.register_component("vanilla:tallnut_health", TallnutHealthComponent)
	Global.component_registry.register_component("vanilla:garlic_health", GarlicHealthComponent)
	Global.component_registry.register_component("vanilla:wallnut_bowling", WallnutBowlingComponent)
	Global.component_registry.register_component("vanilla:pumpkin_health", PumpkinHealthComponent)
	Global.component_registry.register_component("vanilla:armor_magnetizable", ArmorMagnetizableComponent)
	Global.component_registry.register_component("vanilla:magnet_shroom", MagnetShroomComponent)
	Global.component_registry.register_component("vanilla:peashooter_attack", PeaShooterAttackComponent)
	Global.component_registry.register_component("vanilla:puff_shroom_attack", PuffShroomAttackComponent)
	Global.component_registry.register_component("vanilla:sea_shroom_attack", SeaShroomAttackComponent)
	Global.component_registry.register_component("vanilla:sea_shroom", SeaShroomComponent)
	Global.component_registry.register_component("vanilla:cactus_attack", CactusAttackComponent)
	Global.component_registry.register_component("vanilla:cabbage_pult_attack", CabbagePultAttackComponent)
	Global.component_registry.register_component("vanilla:kernel_pult_attack", KernelPultAttackComponent)
	Global.component_registry.register_component("vanilla:melon_pult_attack", MelonPultAttackComponent)
	Global.component_registry.register_component("vanilla:split_pea_attack", SplitPeaAttackComponent)
	Global.component_registry.register_component("vanilla:starfruit_attack", StarFruitAttackComponent)
	Global.component_registry.register_component("vanilla:snow_pea_attack", SnowPeaAttackComponent)
	Global.component_registry.register_component("vanilla:repeater_attack", RepeaterAttackComponent)
	Global.component_registry.register_component("vanilla:potato_mine", PotatoMineComponent)
	Global.component_registry.register_component("vanilla:chomper", ChomperComponent)
	Global.component_registry.register_component("vanilla:cherry_bomb", CherryBombComponent)
	Global.component_registry.register_component("vanilla:cherry_bomb_health", CherryBombHealthComponent)
	Global.component_registry.register_component("vanilla:jalapeno", JalapenoComponent)
	Global.component_registry.register_component("vanilla:jalapeno_health", JalapenoHealthComponent)
	Global.component_registry.register_component("vanilla:hypno_shroom_health", HypnoShroomHealthComponent)
	Global.component_registry.register_component("vanilla:sunflower_sun_produce", SunflowerSunProduceComponent)
	Global.component_registry.register_component("vanilla:normal_zombie_attack", NormalZombieAttackComponent)
	Global.component_registry.register_component("vanilla:newspaper_zombie_attack", NewspaperZombieAttackComponent)
	Global.component_registry.register_component("vanilla:pole_vaulting_zombie_attack", PoleVaultingZombieAttackComponent)
	Global.component_registry.register_component("vanilla:dancing_zombie_attack", DancerAttackComponent)
	Global.component_registry.register_component("vanilla:football_zombie_attack", FootballZombieAttackComponent)
	Global.component_registry.register_component("vanilla:snorkel_zombie_attack", SnorkelZombieAttackComponent)
	Global.component_registry.register_component("vanilla:dolphin_rider_zombie_attack", DolphinRiderAttackComponent)
	Global.component_registry.register_component("vanilla:jack_in_the_box_zombie_attack", JackInTheBoxAttackComponent)
	Global.component_registry.register_component("vanilla:balloon_zombie_attack", BalloonZombieAttackComponent)
	Global.component_registry.register_component("vanilla:digger_zombie_attack", DiggerZombieAttackComponent)
	Global.component_registry.register_component("vanilla:pogo_zombie_attack", PogoZombieAttackComponent)
	Global.component_registry.register_component("vanilla:bobsled_zombie_attack", BobsledZombieAttackComponent)
	Global.component_registry.register_component("vanilla:zombie_yeti_attack", ZombieYetiAttackComponent)
	Global.component_registry.register_component("vanilla:imp_attack", ImpAttackComponent)
	Global.component_registry.register_component("vanilla:ladder_zombie_attack", LadderZombieAttackComponent)
	Global.component_registry.register_component("vanilla:normal_zombie_movement", NormalZombieMovementComponent)
	Global.component_registry.register_component("vanilla:newspaper_zombie_movement", NewspaperZombieMovementComponent)
	Global.component_registry.register_component("vanilla:newspaper_zombie", NewspaperZombieComponent)
	Global.component_registry.register_component("vanilla:ladder_zombie_movement", LadderZombieMovementComponent)
	Global.component_registry.register_component("vanilla:jack_in_the_box_zombie_health", JackInTheBoxZombieHealthComponent)
	Global.component_registry.register_component("vanilla:normal_zombie_health", NormalZombieHealthComponent)
	Global.component_registry.register_component("vanilla:pole_vaulting_health", PoleVaultingZombieHealthComponent)
	Global.component_registry.register_component("vanilla:football_zombie_health", FootballZombieHealthComponent)
	Global.component_registry.register_component("vanilla:pogo_zombie_health", PogoZombieHealthComponent)
	Global.component_registry.register_component("vanilla:bobsled_zombie_health", BobsledZombieHealthComponent)
	Global.component_registry.register_component("vanilla:ladder_zombie_health", LadderZombieHealthComponent)
	Global.component_registry.register_component("vanilla:dancer_health", DancerHealthComponent)
	Global.component_registry.register_component("vanilla:cone_armor", ConeArmorComponent)
	Global.component_registry.register_component("vanilla:bucket_armor", BucketArmorComponent)
	Global.component_registry.register_component("vanilla:screen_door_shield", ScreenDoorShieldComponent)
	Global.component_registry.register_component("vanilla:newspaper_health", NewspaperZombieHealthComponent)
	Global.component_registry.register_component("vanilla:newspaper_shield", NewspaperShieldComponent)
	Global.component_registry.register_component("vanilla:ladder_shield", LadderShieldComponent)
	Global.component_registry.register_component("vanilla:ladder_zombie", LadderZombieComponent)
	Global.component_registry.register_component("vanilla:flag_zombie_health", FlagZombieHealthComponent)
	Global.component_registry.register_component("vanilla:pole_vaulting_movement", PoleVaultingZombieMovementComponent)
	Global.component_registry.register_component("vanilla:football_zombie_movement", FootballZombieMovementComponent)
	Global.component_registry.register_component("vanilla:football_helmet_armor", FootballHelmetArmorComponent)
	Global.component_registry.register_component("vanilla:dancer_movement", DancerMovementComponent)
	Global.component_registry.register_component("vanilla:dancing_zombie_formation", DancingZombieFormationComponent)
	Global.component_registry.register_component("vanilla:backup_dancer_formation", BackupDancerFormationComponent)
	Global.component_registry.register_component("vanilla:grave_rising", GraveRisingComponent)
	Global.component_registry.register_component("vanilla:snorkel_zombie_movement", SnorkelZombieMovementComponent)
	Global.component_registry.register_component("vanilla:snorkel_zombie_health", SnorkelZombieHealthComponent)
	Global.component_registry.register_component("vanilla:dolphin_rider_movement", DolphinRiderZombieMovementComponent)
	Global.component_registry.register_component("vanilla:dolphin_rider_health", DolphinRiderZombieHealthComponent)
	Global.component_registry.register_component("vanilla:sun_movement", SunMovementComponent)
	Global.component_registry.register_component("vanilla:scaredy_shroom_attack", ScaredyShroomAttackComponent)
	Global.component_registry.register_component("vanilla:scaredy_shroom", ScaredyShroomComponent)
	Global.component_registry.register_component("vanilla:fume_shroom_attack", FumeShroomAttackComponent)
	Global.component_registry.register_component("vanilla:grave_buster", GraveBusterComponent)
	Global.component_registry.register_component("vanilla:sun_shroom", SunShroomComponent)
	Global.component_registry.register_component("vanilla:sun_shroom_sun_produce", SunShroomSunProduceComponent)
	Global.component_registry.register_component("vanilla:doom_shroom", DoomShroomComponent)
	Global.component_registry.register_component("vanilla:doom_shroom_health", DoomShroomHealthComponent)
	Global.component_registry.register_component("vanilla:ice_shroom", IceShroomComponent)
	Global.component_registry.register_component("vanilla:squash", SquashComponent)
	Global.component_registry.register_component("vanilla:tangle_kelp", TangleKelpComponent)
	Global.component_registry.register_component("vanilla:spikeweed", SpikeweedAttackComponent)
	Global.component_registry.register_component("vanilla:threepeater_attack", ThreepeaterAttackComponent)
	Global.component_registry.register_component("vanilla:threepeater_lane_movement", ThreepeaterLaneMovementComponent)
	Global.component_registry.register_component("vanilla:torchwood", TorchwoodComponent)
	Global.component_registry.register_component("vanilla:zomboni", ZomboniMovementComponent)
	Global.component_registry.register_component("vanilla:zomboni_health", ZomboniHealthComponent)
	Global.component_registry.register_component("vanilla:gatling_pea_attack", GatlingPeaAttackComponent)
	Global.component_registry.register_component("vanilla:twin_sunflower_produce", TwinSunflowerSunProduceComponent)
	Global.component_registry.register_component("vanilla:spikerock", SpikerockAttackComponent)
	Global.component_registry.register_component("vanilla:spikerock_health", SpikerockHealthComponent)
	Global.component_registry.register_component("vanilla:gloom_shroom_attack", GloomShroomAttackComponent)
	Global.component_registry.register_component("vanilla:winter_melon_attack", WinterMelonAttackComponent)
	Global.component_registry.register_component("vanilla:cattail_attack", CattailAttackComponent)
	Global.component_registry.register_component("vanilla:cattail_homing", CattailHomingMovementComponent)
	Global.component_registry.register_component("vanilla:jack_in_the_box", JackInTheBoxZombieComponent)
	Global.component_registry.register_component("vanilla:jack_in_the_box_movement", JackInTheBoxZombieMovementComponent)
	Global.component_registry.register_component("vanilla:blover", BloverComponent)
	Global.component_registry.register_component("vanilla:plantern", PlanternComponent)
	Global.component_registry.register_component("vanilla:balloon_zombie_health", BalloonZombieHealthComponent)
	Global.component_registry.register_component("vanilla:balloon_zombie_movement", BalloonZombieMovementComponent)
	Global.component_registry.register_component("vanilla:digger_zombie", DiggerZombieMovementComponent)
	Global.component_registry.register_component("vanilla:digger_zombie_health", DiggerZombieHealthComponent)
	Global.component_registry.register_component("vanilla:digger_helmet_armor", DiggerHelmetArmorComponent)
	Global.component_registry.register_component("vanilla:digger_pickaxe_magnetizable", DiggerPickaxeMagnetizableComponent)
	Global.component_registry.register_component("vanilla:pogo_magnetizable", PogoMagnetizableComponent)
	Global.component_registry.register_component("vanilla:jack_box_magnetizable", JackBoxMagnetizableComponent)
	Global.component_registry.register_component("vanilla:pogo_zombie_movement", PogoZombieMovementComponent)
	Global.component_registry.register_component("vanilla:umbrella_leaf", UmbrellaLeafComponent)
	Global.component_registry.register_component("vanilla:marigold_coin_produce", MarigoldCoinProduceComponent)
	Global.component_registry.register_component("vanilla:gold_magnet", GoldMagnetComponent)
	Global.component_registry.register_component("vanilla:coffee_bean", CoffeeBeanComponent)
	Global.component_registry.register_component("vanilla:mushroom_wakeup", MushroomWakeupComponent)
	Global.component_registry.register_component("vanilla:cob_cannon", CobCannonComponent)
	Global.component_registry.register_component("vanilla:lily_pad", LilyPadComponent)
	Global.component_registry.register_component("vanilla:flower_pot", FlowerPotComponent)
	Global.component_registry.register_component("vanilla:lily_pad_health", LilyPadHealthComponent)
	Global.component_registry.register_component("vanilla:flower_pot_health", FlowerPotHealthComponent)
	Global.component_registry.register_component("vanilla:bungee_zombie", BungeeZombieComponent)
	Global.component_registry.register_component("vanilla:zombie_yeti", ZombieYetiMovementComponent)
	Global.component_registry.register_component("vanilla:zombie_yeti_health", ZombieYetiHealthComponent)
	Global.component_registry.register_component("vanilla:catapult_zombie_attack", CatapultZombieAttackComponent)
	Global.component_registry.register_component("vanilla:catapult_zombie", CatapultZombieMovementComponent)
	Global.component_registry.register_component("vanilla:catapult_zombie_health", CatapultZombieHealthComponent)
	Global.component_registry.register_component("vanilla:bobsled_zombie", BobsledZombieMovementComponent)
	Global.component_registry.register_component("vanilla:bobsled_team", BobsledTeamComponent)
	Global.component_registry.register_component("vanilla:bobsled_health", BobsledHealthComponent)
	Global.component_registry.register_component("vanilla:bobsled_status", BobsledStatusComponent)
	Global.component_registry.register_component("vanilla:imp_movement", ImpMovementComponent)
	Global.component_registry.register_component("vanilla:imp_health", ImpHealthComponent)
	Global.component_registry.register_component("vanilla:gargantuar_movement", GargantuarMovementComponent)
	Global.component_registry.register_component("vanilla:gargantuar", GargantuarComponent)
	Global.component_registry.register_component("vanilla:gargantuar_attack", GargantuarAttackComponent)
	Global.component_registry.register_component("vanilla:gargantuar_health", GargantuarHealthComponent)

	Global.component_registry.register_component("vanilla:garden_loot_movement", GardenLootMovementComponent)

	Global.component_registry.register_component("vanilla:zomboss", ZombossComponent)
	Global.component_registry.register_component("vanilla:zomboss_health", ZombossHealthComponent)
	Global.component_registry.register_component("vanilla:zomboss_status", ZombossStatusComponent)
	Global.component_registry.register_component("vanilla:zomboss_ball_movement", ZombossBallMovementComponent)

func _register_rules() -> void:
	rule_registry = LawnBattleRuleRegistry.new()
	rule_registry.register_rule(&"vanilla:house_entry", func(): return HouseEntryRule.new())
	# 生存模式使用专属实现，仍沿用波次规则的查询 ID 与存档键。
	rule_registry.register_rule(&"vanilla:waves", func(settings: LawnBattleRuleConfig) -> WaveRule:
		return SurvivalWaveRule.new() if settings is SurvivalWaveRuleConfig else WaveRule.new()
	, true)
	rule_registry.register_rule(&"vanilla:rake", func(): return RakeRule.new())
	rule_registry.register_rule(&"vanilla:scary_potter_rake", func():
		return preload("res://vanilla/level/adventure/levels/adventure_04_05/scary_potter_rake_rule.gd").new()
	)
	rule_registry.register_rule(&"vanilla:zombie_loot", func(): return ZombieLootRule.new())
	rule_registry.register_rule(&"vanilla:first_coin_loot", func(): return FirstCoinLootRule.new())
	rule_registry.register_rule(&"vanilla:minigames_present_loot", func(): return MinigamesPresentLootRule.new())
	rule_registry.register_rule(&"vanilla:puzzle_present_loot", func():
		var rule := MinigamesPresentLootRule.new()
		rule.mode_id = &"puzzle"
		return rule
	)
	rule_registry.register_rule(&"vanilla:little_zombie_loot", func(): return LittleZombieLootRule.new())
	rule_registry.register_rule(&"vanilla:whack_zombie_loot", func(): return WhackZombieLootRule.new())
	rule_registry.register_rule(&"vanilla:sky_sun", func(): return SkySunRule.new())
	rule_registry.register_rule(&"vanilla:graves", func(): return GraveRule.new())
	rule_registry.register_rule(&"vanilla:lawn_mowers", func(): return LawnMowerRule.new())
	rule_registry.register_rule(&"vanilla:fog", func(): return FogRule.new())
	rule_registry.register_rule(&"vanilla:storm_weather", func(): return StormWeatherRule.new())
	rule_registry.register_rule(&"vanilla:pool_ambush", func(): return PoolAmbushRule.new())
	rule_registry.register_rule(&"vanilla:roof_ambush", func(): return RoofAmbushRule.new())

func _register_entities() -> void:
	var registry := Global.entity_registry
	if not Global.entity_registry.entity_instantiated.is_connected(_initialize_entity):
		Global.entity_registry.entity_instantiated.connect(_initialize_entity)
	if not Global.entity_registry.entity_assembled.is_connected(_configure_entity_position_visual):
		Global.entity_registry.entity_assembled.connect(_configure_entity_position_visual)
	_register_plant_entities(registry)
	_register_zombie_entities(registry)
	_register_projectile_entities(registry)
	_register_shared_entities(registry)

func _register_plant_entities(registry: EntityRegistry) -> void:

	#region 豌豆射手
	_register_plant(registry, "peashooter", "res://vanilla/entities/plants/peashooter/peashooter.tscn")

	registry.register_modifier("peashooter", "classic", "vanilla:classic", func(plant: Plant):
		var attack_comp := PeaShooterAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		_add_blink(plant, _standard_blink_config([&"parameters/OneShot/active"]))
	)
	#endregion

	#region 向日葵
	_register_plant(registry, "sunflower", "res://vanilla/entities/plants/sunflower/sunflower.tscn")

	registry.register_modifier("sunflower", "classic", "vanilla:classic", func(plant: Plant):
		var producer_comp := SunflowerSunProduceComponent.new()
		plant.add_child(producer_comp)
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		_add_blink(plant, _standard_blink_config([&"parameters/OneShot/active"]))
	)
	#endregion

	#region 樱桃炸弹
	_register_plant(registry, "cherry_bomb", "res://vanilla/entities/plants/cherry_bomb/cherry_bomb.tscn")

	registry.register_modifier("cherry_bomb", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := CherryBombHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		var bomb_comp := CherryBombComponent.new()
		plant.add_child(bomb_comp)
	)
	#endregion

	#region 坚果墙
	_register_plant(registry, "wallnut", "res://vanilla/entities/plants/wallnut/wallnut.tscn", {&"nut": true, &"soft_chomp": true})

	registry.register_modifier("wallnut", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_tag(&"first_aid")
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := WallnutHealthComponent.new()
		health_comp.initialize({"max_health": 4000})
		plant.add_child(health_comp)
		_add_blink(plant, {
			"interval_range": Vector2(10.0, 20.0),
			"initial_interval_range": Vector2(10.0, 20.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [
				_blink_variant("parameters/StateMachine/Idle/BlinkTwitch", 1.0),
				_blink_variant("parameters/StateMachine/Idle/BlinkTwice", 6.0),
				_blink_variant("parameters/StateMachine/Idle/BlinkThrice", 3.0),
			],
		})
	)
	var assemble_bowling := func(plant: Plant, variant: StringName):
		var occupancy := GridOccupancyComponent.new()
		occupancy.footprint.clear()
		plant.add_child(occupancy)
		plant.add_tag(&"untargetable")
		plant.remove_tag(&"nut")
		plant.remove_tag(&"soft_chomp")
		plant.add_child(Position3DComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0.0, 0.0, 34.0 / 80.0),
			"radius": 34.0 / 80.0})
		plant.add_child(geometry_comp)
		var bowling_comp := WallnutBowlingComponent.new()
		plant.add_child(bowling_comp)
		bowling_comp.configure_variant(variant)
		plant.planting_feedback = bowling_comp.play_planting_feedback

	registry.register_modifier(&"wallnut", &"wallnut_bowling", &"vanilla:wallnut_bowling",
		assemble_bowling.bind(WallnutBowlingComponent.VARIANT_NORMAL))
	registry.register_modifier(&"wallnut", &"explode_o_nut", &"vanilla:explode_o_nut",
		assemble_bowling.bind(WallnutBowlingComponent.VARIANT_EXPLOSIVE))
	#endregion

	#region 土豆雷
	_register_plant(registry, "potato_mine", "res://vanilla/entities/plants/potato_mine/potato_mine.tscn")
	registry.register_modifier(&"potato_mine", &"garden", &"vanilla:garden_pose", func(plant: PotatoMine):
		plant.set_animation_state(PotatoMine.AnimationState.ARMED, false)
	)

	registry.register_modifier("potato_mine", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 30.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 30.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		var potato_logic_comp := PotatoMineComponent.new()
		potato_logic_comp.initialize({"arming_duration": 15.0, "rise_duration": 1.0, "damage": 1800,
			"trigger_half_extents_3d": Vector3(55.0 / 2.0 / 80.0, 0.15, 30.0 / 160.0),
			"trigger_center_offset_3d": Vector3(55.0 / 2.0 / 80.0 - 0.5, 0.0, 30.0 / 160.0),
			"blast_radius_3d": 60.0 / 80.0, "distance_sample_radius_3d": 200.0 / 80.0,
			"damage_info": {
				"armor_mode": &"hit_front_shield_and_body",
				"corpse_mode": &"remove",
			},
		})

		plant.add_child(potato_logic_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 44.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Armed"],
			"variants": [_blink_variant("parameters/StateMachine/Armed/Blink")],
		})
	)
	#endregion

	#region 寒冰射手
	_register_plant(registry, "snow_pea", "res://vanilla/entities/plants/snow_pea/snow_pea.tscn")

	registry.register_modifier("snow_pea", "classic", "vanilla:classic", func(plant: Plant):
		var attack_comp := SnowPeaAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		_add_blink(plant, _standard_blink_config([&"parameters/OneShot/active"]))
	)
	#endregion

	#region 大嘴花
	_register_plant(registry, "chomper", "res://vanilla/entities/plants/chomper/chomper.tscn")

	registry.register_modifier("chomper", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		var chomper_logic_comp := ChomperComponent.new()
		chomper_logic_comp.initialize({"digest_duration": 40.0, "bite_damage": 40})
		plant.add_child(chomper_logic_comp)
	)
	#endregion

	#region 双发射手
	_register_plant(registry, "repeater", "res://vanilla/entities/plants/repeater/repeater.tscn")

	registry.register_modifier("repeater", "classic", "vanilla:classic", func(plant: Plant):
		var attack_comp := RepeaterAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 60.0 / 160.0), "half_extents": Vector3(0.375, 0.15, 60.0 / 160.0)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		_add_blink(plant, _standard_blink_config([&"parameters/OneShot/active"]))
	)
	#endregion

	#region 小喷菇
	_register_plant(registry, "puff_shroom", "res://vanilla/entities/plants/puff_shroom/puff_shroom.tscn")
	registry.register_tag(&"puff_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("puff_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant, 0.2)
		plant.add_child(MushroomWakeupComponent.new())
		var attack_comp := PuffShroomAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/StateMachine/Idle/OneShot/active"],
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 阳光菇
	_register_plant(registry, "sun_shroom", "res://vanilla/entities/plants/sun_shroom/sun_shroom.tscn")
	registry.register_tag(&"sun_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("sun_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(MushroomWakeupComponent.new())
		plant.add_child(SunShroomComponent.new())
		plant.add_child(SunShroomSunProduceComponent.new())
		for state_name in [&"SmallIdle", &"BigIdle"]:
			_add_blink(plant, {
				"interval_range": Vector2(4.0, 8.0),
				"initial_interval_range": Vector2(4.0, 8.0),
				"blocked_active_paths": [StringName("parameters/StateMachine/%s/OneShot/active" % state_name)],
				"state_machine_path": &"parameters/StateMachine/playback",
				"allowed_states": [state_name],
				"variants": [_blink_variant("parameters/StateMachine/%s/Blink" % state_name)],
			})
	)
	#endregion

	#region 大喷菇
	_register_plant(registry, "fume_shroom", "res://vanilla/entities/plants/fume_shroom/fume_shroom.tscn")
	registry.register_tag(&"fume_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("fume_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(MushroomWakeupComponent.new())
		var attack_comp := FumeShroomAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/StateMachine/Idle/OneShot/active"],
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 墓碑吞噬者
	_register_plant(registry, "grave_buster", "res://vanilla/entities/plants/grave_buster/grave_buster.tscn", {&"grave_remover": true})

	registry.register_modifier("grave_buster", "classic", "vanilla:classic", func(plant: Plant):
		# Geometry 随 Position3D 的下沉自动同步，僵尸可以像原版一样啃食它。
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			"offset_3d": Vector3(0.0, 0.0, 0.5),
			"half_extents": Vector3(0.375, 0.15, 0.5),
		})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		var behavior_comp := GraveBusterComponent.new()
		behavior_comp.initialize({"eating_duration": 4.0})
		plant.add_child(behavior_comp)
	)
	#endregion

	#region 魅惑菇
	_register_plant(registry, "hypno_shroom", "res://vanilla/entities/plants/hypno_shroom/hypno_shroom.tscn")
	registry.register_tag(&"hypno_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("hypno_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant, 0.375, HypnoShroomHealthComponent)
		plant.add_child(MushroomWakeupComponent.new())
	)
	#endregion

	#region 胆小菇
	_register_plant(registry, "scaredy_shroom", "res://vanilla/entities/plants/scaredy_shroom/scaredy_shroom.tscn")
	registry.register_tag(&"scaredy_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("scaredy_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(MushroomWakeupComponent.new())
		var attack_comp := ScaredyShroomAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		plant.add_child(ScaredyShroomComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/StateMachine/Idle/OneShot/active"],
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 寒冰菇
	_register_plant(registry, "ice_shroom", "res://vanilla/entities/plants/ice_shroom/ice_shroom.tscn")
	registry.register_tag(&"ice_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("ice_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(MushroomWakeupComponent.new())
		var ice_logic_comp := IceShroomComponent.new()
		ice_logic_comp.initialize({"fuse_duration": 1.0, "damage": 20})
		plant.add_child(ice_logic_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 毁灭菇
	_register_plant(registry, "doom_shroom", "res://vanilla/entities/plants/doom_shroom/doom_shroom.tscn")
	registry.register_tag(&"doom_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("doom_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant, 0.375, DoomShroomHealthComponent)
		plant.add_child(MushroomWakeupComponent.new())
		var bomb_comp := DoomShroomComponent.new()
		bomb_comp.initialize({"fuse_duration": 1.0, "damage": 1800, "blast_radius": 250.0 / 80.0})
		plant.add_child(bomb_comp)
	)
	#endregion

	#region 睡莲
	_register_plant(registry, "lilypad", "res://vanilla/entities/plants/lily_pad/lily_pad.tscn", {}, &"bottom", true)

	registry.register_modifier("lilypad", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.Water))
		_add_standard_plant_components(plant, 0.12, LilyPadHealthComponent)
		plant.add_child(LilyPadComponent.new())
		plant.add_child(PlantSupportComponent.new())
		if plant.entity_id == &"lilypad":
			_add_blink(plant, _standard_blink_config())
	)
	#endregion

	#region 窝瓜
	_register_plant(registry, "squash", "res://vanilla/entities/plants/squash/squash.tscn")

	registry.register_modifier("squash", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var squash_logic_comp := SquashComponent.new()
		squash_logic_comp.initialize({"damage": 1800})
		plant.add_child(squash_logic_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 三线射手
	_register_plant(registry, "threepeater", "res://vanilla/entities/plants/threepeater/threepeater.tscn")

	registry.register_modifier("threepeater", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := ThreepeaterAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [
				&"parameters/Head1/ShootingOneShot/active",
				&"parameters/Head2/ShootingOneShot/active",
				&"parameters/Head3/ShootingOneShot/active",
			],
			"variants": [
				_blink_variant("parameters/Head1/Blink"),
				_blink_variant("parameters/Head2/Blink"),
				_blink_variant("parameters/Head3/Blink"),
			],
		})
	)
	#endregion

	#region 缠绕水草
	_register_plant(registry, "tangle_kelp", "res://vanilla/entities/plants/tangle_kelp/tangle_kelp.tscn", {&"untargetable": true}, &"main", true)

	registry.register_modifier("tangle_kelp", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.OpenWater))
		_add_standard_plant_components(plant, 0.12)
		if plant.entity_id == &"lilypad":
			_add_blink(plant, _standard_blink_config())
	)

	registry.register_modifier("tangle_kelp", "classic", "vanilla:tangle_kelp", func(plant: Plant):
		plant.add_child(TangleKelpComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 火爆辣椒
	_register_plant(registry, "jalapeno", "res://vanilla/entities/plants/jalapeno/jalapeno.tscn")

	registry.register_modifier("jalapeno", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant, 0.375, JalapenoHealthComponent)
		var behavior_comp := JalapenoComponent.new()
		behavior_comp.initialize({"fuse_duration": 1.0, "damage": 1800})
		plant.add_child(behavior_comp)
	)
	#endregion

	#region 地刺
	_register_plant(registry, "spikeweed", "res://vanilla/entities/plants/spikeweed/spikeweed.tscn", {&"untargetable": true, &"spiky": true})
	registry.register_tag(&"spikeweed", &"requires_flat_ground", &"vanilla", &"classic")

	registry.register_modifier("spikeweed", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.SolidGround))
		_add_standard_plant_components(plant, 0.12)
		if plant.entity_id == &"lilypad":
			_add_blink(plant, _standard_blink_config())
	)

	registry.register_modifier("spikeweed", "classic", "vanilla:spikeweed", func(plant: Plant):
		var attack_comp := SpikeweedAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/AttackOneShot/active"],
			"variants": [_blink_variant("parameters/Blink")],
		})
	)
	#endregion

	#region 火炬树桩
	_register_plant(registry, "torchwood", "res://vanilla/entities/plants/torchwood/torchwood.tscn")

	registry.register_modifier("torchwood", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var torchwood_comp := TorchwoodComponent.new()
		plant.add_child(torchwood_comp)
		var fog_light_comp := FogLightComponent.new()
		fog_light_comp.initialize({"grid_half_extents": Vector2i(1, 1), "max_grid_distance": 1})
		plant.add_child(fog_light_comp)
		_add_blink(plant, _standard_blink_config())
	)
	#endregion

	#region 高坚果
	_register_plant(registry, "tallnut", "res://vanilla/entities/plants/tallnut/tallnut.tscn", {&"nut": true, &"soft_chomp": true, &"blocks_vault": true})

	registry.register_modifier("tallnut", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_tag(&"first_aid")
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		# 原版 GetPlantRect 为 (mX + 10, mY, 80, 80)px。
		geometry_comp.initialize({
			"offset_3d": Vector3(10.0 / 80.0, 0.0, 60.0 / 160.0),
			"half_extents": Vector3(0.5, 0.15, 60.0 / 160.0),
		})
		plant.add_child(geometry_comp)
		var health_comp := TallnutHealthComponent.new()
		health_comp.initialize({"max_health": 8000})
		plant.add_child(health_comp)
		_add_blink(plant, {
			"interval_range": Vector2(10.0, 20.0),
			"initial_interval_range": Vector2(10.0, 20.0),
			"variants": [
				_blink_variant("parameters/BlinkTwice", 7.0),
				_blink_variant("parameters/BlinkThrice", 3.0),
			],
		})
	)
	#endregion

	#region 海蘑菇
	_register_plant(registry, "sea_shroom", "res://vanilla/entities/plants/sea_shroom/sea_shroom.tscn", {}, &"main", true)
	registry.register_tag(&"sea_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("sea_shroom", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.OpenWater))
		_add_standard_plant_components(plant, 0.2)
		plant.add_child(MushroomWakeupComponent.new())
		plant.add_child(SeaShroomComponent.new())
		var attack_comp := SeaShroomAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/BlinkOneShot")],
		})
	)
	#endregion

	#region 路灯花
	_register_plant(registry, "plantern", "res://vanilla/entities/plants/plantern/plantern.tscn")
	registry.register_tag(&"plantern", &"fog_light", &"vanilla", &"classic")

	registry.register_modifier("plantern", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(PlanternComponent.new())
		var fog_light_comp := FogLightComponent.new()
		fog_light_comp.initialize({"grid_half_extents": Vector2i(3, 2), "max_grid_distance": 4})
		plant.add_child(fog_light_comp)
		_add_blink(plant, _standard_blink_config())
	)
	#endregion

	#region 仙人掌
	_register_plant(registry, "cactus", "res://vanilla/entities/plants/cactus/cactus.tscn")

	registry.register_modifier("cactus", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := CactusAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [{
				"request_path": &"parameters/StateMachine/Idle/OneShot/request",
				"active_path": &"parameters/StateMachine/Idle/OneShot/active",
				"seek_path": &"parameters/StateMachine/Idle/BlinkTimeSeek/seek_request",
				"position_path": &"parameters/StateMachine/Idle/Blink/current_position",
			}],
		})
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"IdleHigh"],
			"variants": [_blink_variant("parameters/StateMachine/IdleHigh/Blink")],
		})
	)
	#endregion

	#region 三叶草
	_register_plant(registry, "blover", "res://vanilla/entities/plants/blover/blover.tscn")

	registry.register_modifier("blover", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(BloverComponent.new())
	)
	#endregion

	#region 裂荚射手
	_register_plant(registry, "split_pea", "res://vanilla/entities/plants/split_pea/split_pea.tscn")

	registry.register_modifier("split_pea", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := SplitPeaAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		var front_blink := {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/ShootingOneShot/active"],
			"variants": [_blink_variant("parameters/Blink")],
		}
		_add_blink(plant, front_blink)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/SplitPeaShootingOneShot/active"],
			"variants": [_blink_variant("parameters/SplitPeaBlink")],
		})
	)
	#endregion

	#region 杨桃
	_register_plant(registry, "starfruit", "res://vanilla/entities/plants/starfruit/starfruit.tscn")

	registry.register_modifier("starfruit", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := StarFruitAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, _standard_blink_config())
	)
	#endregion

	#region 南瓜头
	_register_plant(registry, "pumpkin", "res://vanilla/entities/plants/pumpkin/pumpkin.tscn", {&"soft_chomp": true}, &"shell")
	registry.register_tag(&"pumpkin", &"ladder_target", &"vanilla", &"classic")

	registry.register_modifier("pumpkin", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_tag(&"first_aid")
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		# 原版 GetPlantRect: Rect(mX, mY, 100, 80)。根节点对应格内 (40, 40)。
		geometry_comp.initialize({
			"offset_3d": Vector3(10.0 / 80.0, 0.0, 60.0 / 160.0),
			"half_extents": Vector3(50.0 / 80.0, 0.15, 60.0 / 160.0),
		})
		plant.add_child(geometry_comp)
		var health_comp := PumpkinHealthComponent.new()
		health_comp.initialize({"max_health": 4000})
		plant.add_child(health_comp)
	)
	#endregion

	#region 磁力菇
	_register_plant(registry, "magnet_shroom", "res://vanilla/entities/plants/magnet_shroom/magnet_shroom.tscn")
	registry.register_tag(&"magnet_shroom", &"nocturnal", &"vanilla", &"classic")

	registry.register_modifier("magnet_shroom", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(MushroomWakeupComponent.new())
		plant.add_child(MagnetShroomComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 花盆
	_register_plant(registry, "flower_pot", "res://vanilla/entities/plants/flower_pot/flower_pot.tscn", {}, &"bottom")
	registry.register_tag(&"flower_pot", &"roof_support", &"vanilla", &"classic")

	registry.register_modifier("flower_pot", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.Land))
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			"offset_3d": Vector3(0.0, 0.0, 40.0 / 160.0),
			"half_extents": Vector3(0.375, 0.15, 40.0 / 160.0),
		})
		plant.add_child(geometry_comp)
		var health_comp := FlowerPotHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		plant.add_child(FlowerPotComponent.new())
		var support_comp := PlantSupportComponent.new()
		support_comp.height = 26.0 / 80.0
		plant.add_child(support_comp)
	)
	#endregion

	#region 卷心菜投手
	_register_plant(registry, "cabbage_pult", "res://vanilla/entities/plants/cabbage_pult/cabbage_pult.tscn")

	registry.register_modifier("cabbage_pult", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := CabbagePultAttackComponent.new()
		attack_comp.initialize({})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 玉米投手
	_register_plant(registry, "kernel_pult", "res://vanilla/entities/plants/kernel_pult/kernel_pult.tscn")

	registry.register_modifier("kernel_pult", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := KernelPultAttackComponent.new()
		attack_comp.initialize({})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 咖啡豆
	_register_plant(registry, "coffee_bean", "res://vanilla/entities/plants/coffee_bean/coffee_bean.tscn", {&"untargetable": true, &"airborne": true}, &"overlay")
	registry.register_tag(&"coffee_bean", &"wakes_mushrooms", &"vanilla", &"classic")

	registry.register_modifier("coffee_bean", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(CoffeeBeanPlantingRequirementComponent.new())
		_add_standard_plant_components(plant)
		plant.add_child(CoffeeBeanComponent.new())
	)
	#endregion

	#region 大蒜
	_register_plant(registry, "garlic", "res://vanilla/entities/plants/garlic/garlic.tscn", {&"garlic": true})

	registry.register_modifier("garlic", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant, 0.375, GarlicHealthComponent, 400)
		_add_blink(plant, _standard_blink_config())
	)
	#endregion

	#region 叶子保护伞
	_register_plant(registry, "umbrella_leaf", "res://vanilla/entities/plants/umbrella_leaf/umbrella_leaf.tscn")

	registry.register_modifier("umbrella_leaf", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(UmbrellaLeafComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 金盏花
	_register_plant(registry, "marigold", "res://vanilla/entities/plants/marigold/marigold.tscn")

	registry.register_modifier("marigold", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(MarigoldCoinProduceComponent.new())
		_add_blink(plant, _standard_blink_config())
	)
	#endregion

	#region 西瓜投手
	_register_plant(registry, "melon_pult", "res://vanilla/entities/plants/melon_pult/melon_pult.tscn")

	registry.register_modifier("melon_pult", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		var attack_comp := MelonPultAttackComponent.new()
		attack_comp.initialize({})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 机枪射手
	_register_plant(registry, "gatling_pea", "res://vanilla/entities/plants/gatling_pea/gatling_pea.tscn")
	registry.register_tag(&"gatling_pea", &"upgrade_from", &"vanilla", &"classic", &"repeater")
	registry.register_modifier("gatling_pea", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from")))
		_add_standard_plant_components(plant)
		var attack_comp := GatlingPeaAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"blocked_active_paths": [&"parameters/ShootingOneShot/active"],
			"variants": [_blink_variant("parameters/Blink")],
		})
	)
	#endregion

	#region 双子向日葵
	_register_plant(registry, "twin_sunflower", "res://vanilla/entities/plants/twin_sunflower/twin_sunflower.tscn")
	registry.register_tag(&"twin_sunflower", &"upgrade_from", &"vanilla", &"classic", &"sunflower")
	registry.register_modifier("twin_sunflower", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from")))
		_add_standard_plant_components(plant)
		plant.add_child(TwinSunflowerSunProduceComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"variants": [
				_blink_variant("parameters/Blink1"),
				_blink_variant("parameters/Blink2"),
			],
		})
	)
	#endregion

	#region 钢地刺
	_register_plant(registry, "spikerock", "res://vanilla/entities/plants/spikerock/spikerock.tscn", {&"untargetable": true, &"spiky": true})
	registry.register_tag(&"spikerock", &"upgrade_from", &"vanilla", &"classic", &"spikeweed")
	registry.register_tag(&"spikerock", &"requires_flat_ground", &"vanilla", &"classic")
	registry.register_modifier("spikerock", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.SolidGround))
		plant.add_child(PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from")))
		_add_standard_plant_components(plant, 0.12, SpikerockHealthComponent, 450)
		var attack_comp := SpikerockAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 忧郁菇
	_register_plant(registry, "gloom_shroom", "res://vanilla/entities/plants/gloom_shroom/gloom_shroom.tscn")
	registry.register_tag(&"gloom_shroom", &"upgrade_from", &"vanilla", &"classic", &"fume_shroom")
	registry.register_tag(&"gloom_shroom", &"nocturnal", &"vanilla", &"classic")
	registry.register_modifier("gloom_shroom", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from")))
		_add_standard_plant_components(plant)
		plant.add_child(MushroomWakeupComponent.new())
		var attack_comp := GloomShroomAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 香蒲
	_register_plant(registry, "cattail", "res://vanilla/entities/plants/cattail/cattail.tscn", {}, &"main", true)
	registry.register_tag(&"cattail", &"upgrade_from", &"vanilla", &"classic", &"lilypad")
	registry.register_modifier("cattail", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(CattailSupportComponent.new())
		plant.add_child(PlantingSurfaceRequirementComponent.new(PlantingSurfaceRequirementComponent.Surface.Water))
		var upgrade := PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from"))
		upgrade.source_slot = &"bottom"
		plant.add_child(upgrade)
		_add_standard_plant_components(plant, 0.2)
		var attack_comp := CattailAttackComponent.new()
		attack_comp.initialize({"attack_damage": 20})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 冰瓜
	_register_plant(registry, "winter_melon", "res://vanilla/entities/plants/winter_melon/winter_melon.tscn")
	registry.register_tag(&"winter_melon", &"upgrade_from", &"vanilla", &"classic", &"melon_pult")
	registry.register_modifier("winter_melon", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from")))
		_add_standard_plant_components(plant)
		var attack_comp := WinterMelonAttackComponent.new()
		attack_comp.initialize({"attack_damage": 80})
		plant.add_child(attack_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 吸金磁
	_register_plant(registry, "gold_magnet", "res://vanilla/entities/plants/gold_magnet/gold_magnet.tscn")
	registry.register_tag(&"gold_magnet", &"upgrade_from", &"vanilla", &"classic", &"magnet_shroom")
	registry.register_modifier("gold_magnet", "classic", "vanilla:classic", func(plant: Plant):
		plant.add_child(PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from")))
		_add_standard_plant_components(plant)
		plant.add_child(GoldMagnetComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 玉米加农炮
	_register_plant(registry, "cob_cannon", "res://vanilla/entities/plants/cob_cannon/cob_cannon.tscn")
	registry.register_tag(&"cob_cannon", &"upgrade_from", &"vanilla", &"classic", &"kernel_pult")
	registry.register_modifier("cob_cannon", "classic", "vanilla:classic", func(plant: Plant):
		var occupancy := Component.require_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
		occupancy.footprint.append({"offset": Vector2i.RIGHT, "slot": &"main"})
		var upgrade := PlantUpgradeRequirementComponent.new(plant.get_tag(&"upgrade_from"))
		upgrade.source_offsets.append(Vector2i.RIGHT)
		plant.add_child(upgrade)
		plant.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0.5, 0.0, 0.375), "half_extents": Vector3(0.875, 0.15, 0.375)})
		plant.add_child(geometry_comp)
		var health_comp := PlantHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		plant.add_child(health_comp)
		var cannon_comp := CobCannonComponent.new()
		cannon_comp.initialize({
			"target_scene": load("res://vanilla/entities/plants/cob_cannon/cob_cannon_target/cob_cannon_target.tscn"),
		})
		plant.add_child(cannon_comp)
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion

	#region 模仿者
	_register_plant(registry, "imitater", "res://vanilla/entities/plants/imitater/imitater.tscn")
	registry.register_modifier("imitater", "classic", "vanilla:classic", func(plant: Plant):
		_add_standard_plant_components(plant)
		plant.add_child(ImitaterComponent.new())
		_add_blink(plant, {
			"interval_range": Vector2(4.0, 8.0),
			"initial_interval_range": Vector2(4.0, 8.0),
			"state_machine_path": &"parameters/StateMachine/playback",
			"allowed_states": [&"Idle"],
			"variants": [_blink_variant("parameters/StateMachine/Idle/Blink")],
		})
	)
	#endregion


func _register_zombie_entities(registry: EntityRegistry) -> void:
	var preview_order := zombie_preview_order

	#region 普通僵尸
	registry.register_scene_path("normal_zombie", "res://vanilla/entities/zombies/normal_zombie/normal_zombie.tscn", "zombie")
	preview_order[&"normal_zombie"] = 1

	registry.register_modifier("normal_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		_add_plain_zombie_components(zombie)
	)
	#endregion

	#region 旗帜僵尸
	registry.register_scene_path("flag_zombie", "res://vanilla/entities/zombies/flag_zombie/flag_zombie.tscn", "zombie")
	preview_order[&"flag_zombie"] = 0

	registry.register_modifier("flag_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		# 原版旗帜僵尸固定 mVelX = 0.45；根位移格速为 0.45 × 47/80。
		_add_plain_zombie_components(zombie, FlagZombieHealthComponent.new(), {
			"speed_range": Vector2.ONE * (0.45 * 47.0 / 80.0),
		})
	)
	#endregion

	#region 路障僵尸
	registry.register_scene_path("conehead_zombie", "res://vanilla/entities/zombies/conehead_zombie/conehead_zombie.tscn", "zombie")
	preview_order[&"conehead_zombie"] = 1

	registry.register_modifier("conehead_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		_add_plain_zombie_components(zombie)
		var armor_comp := ConeArmorComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
	)
	#endregion

	#region 撑杆僵尸
	registry.register_scene_path("pole_vaulting_zombie", "res://vanilla/entities/zombies/pole_vaulting_zombie/pole_vaulting_zombie.tscn", "zombie")
	preview_order[&"pole_vaulting_zombie"] = 2

	registry.register_modifier("pole_vaulting_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(PoleVaultingZombieStatusComponent.new())
		var attack_comp := PoleVaultingZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := PoleVaultingZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(PoleVaultingZombieDropComponent.new())
		var health_comp := PoleVaultingZombieHealthComponent.new()
		health_comp.initialize({
			"max_health": 500,
		})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		# 原版撑杆与普通僵尸共用默认防御矩形，项目中也共用同一基础 Geometry。
		geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0), "half_extents": Vector3(0.2625, 0.15, 110.0 / 160.0)})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 铁桶僵尸
	registry.register_scene_path("buckethead_zombie", "res://vanilla/entities/zombies/buckethead_zombie/buckethead_zombie.tscn", "zombie")
	preview_order[&"buckethead_zombie"] = 1

	registry.register_modifier("buckethead_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		_add_plain_zombie_components(zombie)
		var armor_comp := BucketArmorComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
		var magnetic_comp := ArmorMagnetizableComponent.new()
		magnetic_comp.armor_sprite = (zombie as BucketheadZombie).bucket_node
		zombie.add_child(magnetic_comp)
	)
	#endregion

	#region 读报僵尸
	registry.register_scene_path("newspaper_zombie", "res://vanilla/entities/zombies/newspaper_zombie/newspaper_zombie.tscn", "zombie")
	preview_order[&"newspaper_zombie"] = 1

	registry.register_modifier("newspaper_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZombieStatusComponent.new())
		var attack_comp := NewspaperZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := NewspaperZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(NewspaperZombieDropComponent.new())
		var health_comp := NewspaperZombieHealthComponent.new()
		health_comp.initialize({
			"max_health": 270,
		})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0), "half_extents": Vector3(0.2625, 0.15, 110.0 / 160.0)})
		zombie.add_child(geometry_comp)
		var armor_comp := NewspaperShieldComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
		var gameplay_comp := NewspaperZombieComponent.new()
		gameplay_comp.initialize({})
		zombie.add_child(gameplay_comp)
	)
	#endregion

	#region 铁栅门僵尸
	registry.register_scene_path("screen_door_zombie", "res://vanilla/entities/zombies/screen_door_zombie/screen_door_zombie.tscn", "zombie")
	preview_order[&"screen_door_zombie"] = 1

	registry.register_modifier("screen_door_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		_add_plain_zombie_components(zombie)
		var armor_comp := ScreenDoorShieldComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
		var magnetic_comp := ArmorMagnetizableComponent.new()
		magnetic_comp.armor_sprite = (zombie as ScreenDoorZombie).screen_door_node
		zombie.add_child(magnetic_comp)
	)
	#endregion

	#region 橄榄球僵尸
	registry.register_scene_path("football_zombie", "res://vanilla/entities/zombies/football_zombie/football_zombie.tscn", "zombie")
	preview_order[&"football_zombie"] = 2

	registry.register_modifier("football_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZombieStatusComponent.new())
		var attack_comp := FootballZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := FootballZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(FootballZombieDropComponent.new())
		var health_comp := FootballZombieHealthComponent.new()
		health_comp.initialize({
			"max_health": 270,
		})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		# 原版防御矩形为 Rect(50, 0, 57, 115)，实体根对应 mX + 65px。
		geometry_comp.initialize({
			"offset_3d": Vector3(13.5 / 80.0, 0, 115.0 / 160.0),
			"half_extents": Vector3(57.0 / 160.0, 0.15, 115.0 / 160.0),
		})
		zombie.add_child(geometry_comp)
		var armor_comp := FootballHelmetArmorComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
		# 原版磁力菇可以吸走橄榄球头盔。
		var magnetic_comp := ArmorMagnetizableComponent.new()
		magnetic_comp.armor_sprite = (zombie as FootballZombie).helmet_node
		zombie.add_child(magnetic_comp)
	)
	#endregion

	#region 舞王僵尸
	registry.register_scene_path("dancing_zombie", "res://vanilla/entities/zombies/dancing_zombie/dancing_zombie.tscn", "zombie")
	preview_order[&"dancing_zombie"] = 4
	registry.register_modifier("dancing_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		_add_dancer_components(zombie, 500, false, DancingZombieFormationComponent.new())
	)
	#endregion

	#region 伴舞僵尸
	registry.register_scene_path("backup_dancer", "res://vanilla/entities/zombies/backup_dancer/backup_dancer.tscn", "zombie")
	preview_order[&"backup_dancer"] = 5
	registry.register_modifier("backup_dancer", "classic", "vanilla:classic", func(zombie: Zombie):
		_add_dancer_components(zombie, 270, true, BackupDancerFormationComponent.new())
	)
	#endregion

	#region 潜水僵尸
	registry.register_scene_path("snorkel_zombie", "res://vanilla/entities/zombies/snorkel_zombie/snorkel_zombie.tscn", "zombie")
	preview_order[&"snorkel_zombie"] = 3
	registry.register_modifier("snorkel_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(SnorkelZombieStatusComponent.new())
		var attack_comp := SnorkelZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := SnorkelZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(SnorkelZombieDropComponent.new())
		var health_comp := SnorkelZombieHealthComponent.new()
		health_comp.initialize({"max_health": 270})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			"offset_3d": Vector3(-22.0 / 80.0, 0.0, 115.0 / 160.0),
			"half_extents": Vector3(62.0 / 160.0, 0.15, 115.0 / 160.0),
		})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 冰车僵尸
	registry.register_scene_path("zomboni", "res://vanilla/entities/zombies/zomboni/zomboni.tscn", "zombie", {&"spike_vulnerable_vehicle": true})
	preview_order[&"zomboni"] = 3

	registry.register_modifier("zomboni", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZomboniStatusComponent.new())
		zombie.add_child(Position3DComponent.new())
		var health_comp := ZomboniHealthComponent.new()
		health_comp.initialize({"max_health": 1350})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			# 原版受击 Rect(0, -13, 153, 140)，与碾压框同中心，两侧各宽 10px。
			"offset_3d": (zombie as Zomboni).get_original_box_offset(),
			"half_extents": Vector3(153.0 / 160.0, 0.3, 140.0 / 160.0),
		})
		zombie.add_child(geometry_comp)
		var movement_comp := ZomboniMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
	)
	#endregion

	#region 海豚僵尸
	registry.register_scene_path("dolphin_rider_zombie", "res://vanilla/entities/zombies/dolphin_rider_zombie/dolphin_rider_zombie.tscn", "zombie")
	preview_order[&"dolphin_rider_zombie"] = 4
	registry.register_modifier("dolphin_rider_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(DolphinRiderZombieStatusComponent.new())
		var attack_comp := DolphinRiderAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := DolphinRiderZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(DolphinRiderZombieDropComponent.new())
		var health_comp := DolphinRiderZombieHealthComponent.new()
		health_comp.initialize({"max_health": 500})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			"offset_3d": Vector3(-0.1, 0.0, 110.0 / 160.0),
			"half_extents": Vector3(42.0 / 160.0, 0.15, 110.0 / 160.0),
		})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 小丑僵尸
	registry.register_scene_path("jack_in_the_box_zombie", "res://vanilla/entities/zombies/jack_in_the_box_zombie/jack_in_the_box_zombie.tscn", "zombie")
	preview_order[&"jack_in_the_box_zombie"] = 5
	registry.register_modifier(&"jack_in_the_box_zombie", &"classic", &"vanilla:classic", func(zombie: Zombie):
		zombie.add_child(JackBoxMagnetizableComponent.new())
		zombie.add_child(JackInTheBoxZombieStatusComponent.new())
		var attack_comp := JackInTheBoxAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := JackInTheBoxZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(JackInTheBoxZombieDropComponent.new())
		var health_comp := JackInTheBoxZombieHealthComponent.new()
		health_comp.initialize({"max_health": 500})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0), "half_extents": Vector3(42.0 / 160.0, 0.15, 110.0 / 160.0)})
		zombie.add_child(geometry_comp)
		var gameplay_comp := JackInTheBoxZombieComponent.new()
		gameplay_comp.initialize({})
		zombie.add_child(gameplay_comp)
	)
	#endregion

	#region 气球僵尸
	registry.register_scene_path("balloon_zombie", "res://vanilla/entities/zombies/balloon_zombie/balloon_zombie.tscn", "zombie")
	preview_order[&"balloon_zombie"] = 6
	registry.register_modifier("balloon_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(BalloonZombieStatusComponent.new())
		var attack_comp := BalloonZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := BalloonZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(BalloonZombieDropComponent.new())
		var health_comp := BalloonZombieHealthComponent.new()
		health_comp.initialize({"max_health": 270})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-8.0 / 80.0, 0, 90.0 / 160.0), "half_extents": Vector3(42.0 / 160.0, 0.15, 90.0 / 160.0)})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 矿工僵尸
	registry.register_scene_path("digger_zombie", "res://vanilla/entities/zombies/digger_zombie/digger_zombie.tscn", "zombie")
	preview_order[&"digger_zombie"] = 7
	registry.register_modifier("digger_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(DiggerZombieStatusComponent.new())
		var attack_comp := DiggerZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(DiggerZombieDropComponent.new())
		var health_comp := DiggerZombieHealthComponent.new()
		health_comp.initialize({"max_health": 270})
		zombie.add_child(health_comp)
		var armor_comp := DiggerHelmetArmorComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
		var movement_comp := DiggerZombieMovementComponent.new()
		movement_comp.initialize({})
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			"offset_3d": movement_comp.tunnel_geometry_offset,
			"half_extents": movement_comp.tunnel_geometry_half_extents,
		})
		zombie.add_child(geometry_comp)
		zombie.add_child(movement_comp)
		zombie.add_child(DiggerPickaxeMagnetizableComponent.new())
	)
	#endregion

	#region 跳跳僵尸
	registry.register_scene_path("pogo_zombie", "res://vanilla/entities/zombies/pogo_zombie/pogo_zombie.tscn", "zombie")
	preview_order[&"pogo_zombie"] = 8
	registry.register_modifier("pogo_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(PogoMagnetizableComponent.new())
		zombie.add_child(PogoZombieStatusComponent.new())
		var attack_comp := PogoZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := PogoZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(PogoZombieDropComponent.new())
		var health_comp := PogoZombieHealthComponent.new()
		health_comp.initialize({"max_health": 500})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 115.0 / 160.0), "half_extents": Vector3(42.0 / 160.0, 0.15, 115.0 / 160.0)})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 雪橇僵尸
	registry.register_scene_path("bobsled_zombie", "res://vanilla/entities/zombies/bobsled_zombie/bobsled_zombie.tscn", "zombie")
	preview_order[&"bobsled_zombie"] = 12
	registry.register_modifier("bobsled_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(BobsledZombieStatusComponent.new())
		var attack_comp := BobsledZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(BobsledZombieDropComponent.new())
		var health_comp := BobsledZombieHealthComponent.new()
		health_comp.initialize({"max_health": 270})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({
			"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0),
			"half_extents": Vector3(42.0 / 160.0, 0.15, 110.0 / 160.0),
		})
		zombie.add_child(geometry_comp)
		var movement_comp := BobsledZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
	)

	# 雪橇作为独立战斗目标承伤，队员在编组期间不独立受击。
	registry.register_scene_path("bobsled", "res://vanilla/entities/zombies/bobsled_zombie/bobsled/bobsled.tscn", "zombie", {&"unchompable": true})
	registry.register_modifier("bobsled", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(BobsledStatusComponent.new())
		var position_comp := Position3DComponent.new()
		position_comp.sync_visual_position = false
		zombie.add_child(position_comp)
		var health_comp := BobsledHealthComponent.new()
		health_comp.initialize({"max_health": 300})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		# 原版整队受击框 Rect(-50, 0, 275, 115)，按队员逻辑原点 mX+65 换算。
		geometry_comp.initialize({
			"offset_3d": Vector3(22.5 / 80.0, 0, 110.0 / 160.0),
			"half_extents": Vector3(275.0 / 160.0, 0.15, 110.0 / 160.0),
		})
		zombie.add_child(geometry_comp)
		var team_comp := BobsledTeamComponent.new()
		team_comp.initialize({})
		zombie.add_child(team_comp)
	)
	#endregion

	#region 投篮车僵尸
	registry.register_scene_path("catapult_zombie","res://vanilla/entities/zombies/catapult_zombie/catapult_zombie.tscn","zombie", {&"spike_vulnerable_vehicle": true})
	preview_order[&"catapult_zombie"] = 11
	registry.register_modifier("catapult_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZombieStatusComponent.new())
		var attack_comp := CatapultZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := CatapultZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		var health_comp := CatapultZombieHealthComponent.new()
		health_comp.initialize({"max_health": 850})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(0, 0, 0.875), "half_extents": Vector3(0.85, 0.3, 0.875)})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 雪人僵尸
	registry.register_scene_path("zombie_yeti", "res://vanilla/entities/zombies/zombie_yeti/zombie_yeti.tscn", "zombie")
	preview_order[&"zombie_yeti"] = 10
	registry.register_modifier("zombie_yeti", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZombieStatusComponent.new())
		var attack_comp := ZombieYetiAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := ZombieYetiMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(ZombieYetiDropComponent.new())
		var health_comp := ZombieYetiHealthComponent.new()
		health_comp.initialize({"max_health": 1350})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0), "half_extents": Vector3(42.0 / 160.0, 0.15, 110.0 / 160.0)})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 蹦极僵尸
	registry.register_scene_path("bungee_zombie", "res://vanilla/entities/zombies/bungee_zombie/bungee_zombie.tscn", "zombie")
	preview_order[&"bungee_zombie"] = 9
	registry.register_modifier("bungee_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(BungeeZombieStatusComponent.new())
		zombie.add_child(Position3DComponent.new())
		var health_comp := BungeeZombieHealthComponent.new()
		health_comp.initialize({"max_health": 450})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3.ZERO, "half_extents": Vector3(42.0 / 160.0, 0.15, 55.0 / 80.0)})
		zombie.add_child(geometry_comp)
		var gameplay_comp := BungeeZombieComponent.new()
		gameplay_comp.initialize({})
		zombie.add_child(gameplay_comp)
	)
	#endregion

	#region 巨人僵尸
	registry.register_scene_path("gargantuar", "res://vanilla/entities/zombies/gargantuar/gargantuar.tscn", "zombie")
	preview_order[&"gargantuar"] = 13
	registry.register_modifier("gargantuar", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZombieStatusComponent.new())
		var movement_comp := GargantuarMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		var health_comp := GargantuarHealthComponent.new()
		health_comp.initialize({"max_health": 3000})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		# 原版矩形中心扣除绘制偏移 15px，再换算至本项目 BodyCorrect 对应的根原点。
		geometry_comp.initialize({"offset_3d": Vector3((45.5 - 15.0 - 50.802643) / 80.0, 0.0, 154.0 / 160.0), "half_extents": Vector3(125.0 / 160.0, 0.15, 154.0 / 160.0)})
		zombie.add_child(geometry_comp)
		var gargantuar_comp := GargantuarComponent.new()
		gargantuar_comp.initialize({})
		zombie.add_child(gargantuar_comp)
		var attack_comp := GargantuarAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
	)
	#endregion

	#region 小鬼僵尸
	registry.register_scene_path("imp", "res://vanilla/entities/zombies/imp/imp.tscn", "zombie")
	preview_order[&"imp"] = 14
	registry.register_modifier("imp", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ImpStatusComponent.new())
		var attack_comp := ImpAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := ImpMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(ImpDropComponent.new())
		var health_comp := ImpHealthComponent.new()
		health_comp.initialize({"max_health": 270})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-8.0 / 80.0, 0.0, 115.0 / 160.0), "half_extents": Vector3(42.0 / 160.0, 0.15, 115.0 / 160.0)})
		zombie.add_child(geometry_comp)
	)
	#endregion

	#region 梯子僵尸
	registry.register_scene_path("ladder_zombie", "res://vanilla/entities/zombies/ladder_zombie/ladder_zombie.tscn", "zombie")
	preview_order[&"ladder_zombie"] = 3

	registry.register_modifier("ladder_zombie", "classic", "vanilla:classic", func(zombie: Zombie):
		zombie.add_child(ZombieStatusComponent.new())
		var attack_comp := LadderZombieAttackComponent.new()
		attack_comp.initialize({})
		zombie.add_child(attack_comp)
		var movement_comp := LadderZombieMovementComponent.new()
		movement_comp.initialize({})
		zombie.add_child(movement_comp)
		zombie.add_child(Position3DComponent.new())
		zombie.add_child(LadderZombieDropComponent.new())
		var health_comp := LadderZombieHealthComponent.new()
		health_comp.initialize({"max_health": 500})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0), "half_extents": Vector3(0.3125, 0.15, 110.0 / 160.0)})
		zombie.add_child(geometry_comp)
		var armor_comp := LadderShieldComponent.new()
		armor_comp.initialize({})
		zombie.add_child(armor_comp)
		var magnetic_comp := ArmorMagnetizableComponent.new()
		magnetic_comp.armor_sprite = (zombie as LadderZombie).ladder_node
		zombie.add_child(magnetic_comp)
		var gameplay_comp := LadderZombieComponent.new()
		gameplay_comp.initialize({})
		zombie.add_child(gameplay_comp)
	)
	#endregion

	#region 僵王博士
	registry.register_scene_path(&"zomboss", "res://vanilla/entities/zombies/zomboss/zomboss.tscn", &"zombie")
	registry.register_tag(&"zomboss", &"unchompable", &"vanilla:classic")
	registry.register_modifier(&"zomboss", &"classic", &"vanilla:classic", func(zombie: Zombie):
		zombie.faction = Character.Faction.Zombie
		var position_comp := Position3DComponent.new()
		position_comp.sync_visual_position = false
		zombie.add_child(position_comp)
		zombie.add_child(ZombossStatusComponent.new())
		var health_comp := ZombossHealthComponent.new()
		health_comp.initialize({"max_health": 40000})
		zombie.add_child(health_comp)
		var geometry_comp := BoxGeometryComponent.new()
		geometry_comp.initialize({"offset_3d": Vector3(8.875, 2.8, 110.0 / 160.0), "half_extents": Vector3(0.5625, 2.5, 110.0 / 160.0), "mirror_with_facing": false})
		geometry_comp.set_blocked(&"boss_head_hidden", true)
		zombie.add_child(geometry_comp)
		var gameplay_comp := ZombossComponent.new()
		gameplay_comp.initialize({})
		zombie.add_child(gameplay_comp)
	)
	#endregion


func _register_projectile_entities(registry: EntityRegistry) -> void:
	#region 玉米加农炮炮弹
	registry.register_scene_path("corn_cob", "res://vanilla/entities/projectiles/corn_cob/corn_cob.tscn", "projectile")
	registry.register_modifier("corn_cob", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.damage = 1800
		projectile.add_child(CornCobMovementComponent.new())
	)
	#endregion

	#region 僵王冰火球
	for kind in ["ice", "fire"]:
		var id := StringName("zomboss_%sball" % kind)
		registry.register_scene_path(id, "res://vanilla/entities/zombies/zomboss/%s/%s.tscn" % [id, id], &"board_object")
		registry.register_modifier(id, &"classic", &"vanilla:classic", func(ball: Entity):
			var position_comp := Position3DComponent.new()
			position_comp.sync_depth_sort = true
			ball.add_child(position_comp)
			ball.add_child(ZombossBallMovementComponent.new())
		)
	#endregion

	#region 篮球
	registry.register_scene_path(
		&"umbrella_reflect",
		"res://vanilla/entities/projectiles/basketball/umbrella_reflect.tscn",
		&"effect",
	)
	registry.register_scene_path(
		"basketball",
		"res://vanilla/entities/projectiles/basketball/basketball.tscn",
		"projectile",
	)
	registry.register_modifier("basketball", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.damage = 75
		projectile.add_child(LobbedMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 豌豆
	registry.register_scene_path("pea", "res://vanilla/entities/projectiles/pea/pea.tscn", "projectile")

	registry.register_modifier("pea", "classic", "vanilla:classic", func(projectile: Projectile):
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 冰瓜弹体
	registry.register_scene_path("frozen_melon", "res://vanilla/entities/projectiles/frozen_melon/frozen_melon.tscn", "projectile")
	registry.register_modifier("frozen_melon", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.add_child(LobbedMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 香蒲追踪尖刺
	registry.register_scene_path("cattail_spike", "res://vanilla/entities/projectiles/cattail_spike/cattail_spike.tscn", "projectile")
	registry.register_modifier("cattail_spike", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.add_child(CattailHomingMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 寒冰豌豆
	registry.register_scene_path("frozen_pea", "res://vanilla/entities/projectiles/frozen_pea/frozen_pea.tscn", "projectile")

	registry.register_modifier("frozen_pea", "classic", "vanilla:classic", func(projectile: Projectile):
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 火焰豌豆
	registry.register_scene_path("fire_pea", "res://vanilla/entities/projectiles/fire_pea/FirePea.tscn", "projectile")

	registry.register_modifier("fire_pea", "classic", "vanilla:classic", func(projectile: Projectile):
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 火焰
	registry.register_scene_path("fire", "res://vanilla/global/shared_content/fire/fire.tscn", "effect")
	#endregion

	#region 孢子
	registry.register_scene_path("puff", "res://vanilla/entities/projectiles/puff/puff.tscn", "projectile")

	registry.register_modifier("puff", "classic", "vanilla:classic", func(projectile: Projectile):
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.16})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 胆小菇孢子
	registry.register_scene_path("scaredy_puff", "res://vanilla/entities/projectiles/puff/puff.tscn", "projectile")

	registry.register_modifier("scaredy_puff", "classic", "vanilla:classic", func(projectile: Projectile):
		(projectile as Puff).max_lifetime = 3.0
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.16})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 尖刺
	registry.register_scene_path("spike", "res://vanilla/entities/projectiles/spike/spike.tscn", "projectile")

	registry.register_modifier("spike", "classic", "vanilla:classic", func(projectile: Projectile):
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 星星
	registry.register_scene_path("star", "res://vanilla/entities/projectiles/star/star.tscn", "projectile")

	registry.register_modifier("star", "classic", "vanilla:classic", func(projectile: Projectile):
		var movement_comp := FlyMovementComponent.new()
		movement_comp.initialize({"direction": Vector3.ZERO, "speed": 0.0})
		projectile.add_child(movement_comp)
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 卷心菜
	registry.register_scene_path("cabbage", "res://vanilla/entities/projectiles/cabbage/cabbage.tscn", "projectile")

	registry.register_modifier("cabbage", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.add_child(LobbedMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 玉米粒
	registry.register_scene_path("kernel", "res://vanilla/entities/projectiles/kernel/kernel.tscn", "projectile")

	registry.register_modifier("kernel", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.add_child(LobbedMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 黄油
	registry.register_scene_path("butter", "res://vanilla/entities/projectiles/butter/butter.tscn", "projectile")

	registry.register_modifier("butter", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.add_child(LobbedMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

	#region 西瓜
	registry.register_scene_path("melon", "res://vanilla/entities/projectiles/melon/melon.tscn", "projectile")

	registry.register_modifier("melon", "classic", "vanilla:classic", func(projectile: Projectile):
		projectile.add_child(LobbedMovementComponent.new())
		var geometry_comp := SphereGeometryComponent.new()
		geometry_comp.initialize({"radius": 0.2})
		projectile.add_child(geometry_comp)
		projectile.add_child(Position3DComponent.new())
	)
	#endregion

func _register_shared_entities(registry: EntityRegistry) -> void:
	# 竖线顶部为放置原点，关卡负责提供分界位置。
	registry.register_scene_path(&"stripe", "res://vanilla/global/shared_content/stripe/stripe.tscn", &"board_object")

	registry.register_scene_path(&"crazy_dave", "res://vanilla/entities/crazy_dave/crazy_dave.tscn", &"npc")

	#region 蜗牛
	registry.register_scene_path(&"stinky", "res://vanilla/global/shared_content/stinky/stinky.tscn", &"npc")
	#endregion

	# 睡眠标记挂在植物下，由植物负责创建、清除和保存，不单独加入场地容器。
	registry.register_scene_path(&"sleeping_zzz", "res://vanilla/global/shared_content/sleeping_zzz/sleeping_zzz.tscn", &"effect")
	registry.register_scene_path(&"sprout", "res://vanilla/global/shared_content/garden_sprout/garden_sprout.tscn", &"effect")
	registry.register_scene_path(&"garden_flower_pot", "res://vanilla/global/shared_content/garden_flower_pot/garden_flower_pot.tscn", &"garden_prop")
	registry.register_scene_path(&"garden_water_pot", "res://vanilla/global/shared_content/garden_water_pot/garden_water_pot.tscn", &"garden_prop")
	for id in [&"watering_can", &"fertilizer", &"bug_spray", &"phonograph", &"tree_food"]:
		registry.register_scene_path(id, "res://vanilla/global/shared_content/%s/%s.tscn" % [id, id], &"effect")

	#region 僵王专用粒子
	for id in [&"boss_explosion", &"boss_spit_fire", &"boss_spit_ice", &"boss_fireball_trail", &"boss_iceball_trail", &"boss_fireball_death", &"boss_iceball_death", &"boss_smoke"]:
		registry.register_scene_path(id, "res://vanilla/entities/zombies/zomboss/particles/%s/%s.tscn" % [id, id], &"effect")
	#endregion

	registry.register_scene_path(&"dropped_sunflower_trophy", "res://vanilla/global/shared_content/dropped_sunflower_trophy/dropped_sunflower_trophy.tscn", &"collectible")
	registry.register_modifier(&"dropped_sunflower_trophy", &"classic", &"vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)

	#region 普通奖杯
	registry.register_scene_path(&"dropped_trophy", "res://vanilla/global/shared_content/dropped_trophy/dropped_trophy.tscn", &"collectible")
	registry.register_modifier(&"dropped_trophy", &"classic", &"vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 雨水落地与泳池涟漪
	registry.register_scene_path("rain_splash", "res://vanilla/global/shared_content/rain/rain_splash/rain_splash.tscn", "effect")
	registry.register_scene_path("rain_circle", "res://vanilla/global/shared_content/rain/rain_circle/rain_circle.tscn", "effect")
	#endregion

	#region 阳光
	registry.register_scene_path("sun", "res://vanilla/global/shared_content/sun/sun.tscn", "collectible")

	registry.register_modifier("sun", "classic", "vanilla:classic", func(entity: Entity): entity.add_child(SunMovementComponent.new()))
	#endregion

	registry.register_scene_path(&"dropped_award_card", "res://vanilla/global/shared_content/dropped_award_card/dropped_award_card.tscn", &"collectible")
	registry.register_modifier(&"dropped_award_card", &"classic", &"vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)

	#region 掉落卡牌
	registry.register_scene_path(
		"dropped_card",
		"res://vanilla/global/shared_content/dropped_card/dropped_card.tscn",
		"collectible",
	)
	registry.register_modifier("dropped_card", "classic", "vanilla:classic", func(entity: Entity):
		var movement_comp := DroppedCardMovementComponent.new()
		entity.add_child(movement_comp)
	)
	#endregion

	#region 砸罐子花瓶
	registry.register_scene_path(
		"scary_pot",
		"res://vanilla/global/shared_content/scary_pot/scary_pot.tscn",
		"board_object",
	)
	registry.register_modifier("scary_pot", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	registry.register_scene_path(
		"vase_shatter",
		"res://vanilla/global/shared_content/scary_pot/vase_shatter.tscn",
		"effect",
	)
	registry.register_scene_path(
		"dropped_vase",
		"res://vanilla/global/shared_content/dropped_vase/dropped_vase.tscn",
		"collectible",
	)
	registry.register_modifier("dropped_vase", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 掉落僵尸纸条
	registry.register_scene_path(
		"dropped_note",
		"res://vanilla/global/shared_content/dropped_note/dropped_note.tscn",
		"collectible",
	)
	registry.register_modifier("dropped_note", "classic", "vanilla:classic", func(entity: Entity):
		var movement_comp := DroppedAwardMovementComponent.new()
		movement_comp.ground_offset = Vector2(15.0, 35.0)
		movement_comp.ground_bounds = Vector2(50.0, 491.0)
		entity.add_child(movement_comp)
	)
	#endregion

	#region 掉落郊区图鉴
	registry.register_scene_path(
		"dropped_almanac",
		"res://vanilla/global/shared_content/dropped_almanac/dropped_almanac.tscn",
		"collectible",
	)
	registry.register_modifier("dropped_almanac", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 小游戏礼盒
	registry.register_scene_path(
		"mode_unlock_present",
		"res://vanilla/global/shared_content/mode_unlock_present/mode_unlock_present.tscn",
		"collectible",
	)
	registry.register_modifier("mode_unlock_present", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(ModeUnlockPresentMovementComponent.new())
	)
	#endregion

	#region 浇水壶奖励
	registry.register_scene_path(&"dropped_watering_can", "res://vanilla/global/shared_content/dropped_watering_can/dropped_watering_can.tscn", &"collectible")
	registry.register_modifier(&"dropped_watering_can", &"classic", &"vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 汽车钥匙
	registry.register_scene_path(
		"carkeys",
		"res://vanilla/global/shared_content/dropped_carkeys/dropped_carkeys.tscn",
		"collectible",
	)
	registry.register_modifier("carkeys", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 玉米卷
	registry.register_scene_path(
		"taco",
		"res://vanilla/global/shared_content/taco/taco.tscn",
		"collectible",
	)
	registry.register_modifier("taco", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 大型奖励拾取星芒
	registry.register_scene_path(
		"present_pickup",
		"res://vanilla/global/shared_content/present_pickup/present_pickup.tscn",
		"effect",
	)
	#endregion

	#region 最终奖励拾取特效
	registry.register_scene_path(
		"award_pickup",
		"res://vanilla/global/shared_content/award_pickup/award_pickup.tscn",
		"effect",
	)
	registry.register_scene_path(
		"starburst",
		"res://vanilla/global/shared_content/starburst/starburst.tscn",
		"effect",
	)
	#endregion

	#region 掉落铲子
	registry.register_scene_path(
		"dropped_shovel",
		"res://vanilla/global/shared_content/dropped_shovel/dropped_shovel.tscn",
		"collectible",
	)
	registry.register_modifier("dropped_shovel", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(DroppedAwardMovementComponent.new())
	)
	#endregion

	#region 战斗花园掉落
	for loot_id in [&"present_plant", &"chocolate"]:
		registry.register_scene_path(loot_id, "res://vanilla/global/shared_content/garden_loot/%s.tscn" % loot_id, &"collectible")
		registry.register_modifier(loot_id, &"classic", &"vanilla:classic", func(entity: Entity):
			entity.add_child(GardenLootMovementComponent.new())
		)
	#endregion

	#region 钱币
	for coin_id in [&"coin_silver", &"coin_gold", &"diamond"]:
		registry.register_scene_path(
			coin_id,
			"res://vanilla/global/shared_content/%s/%s.tscn" % [coin_id, coin_id],
			"collectible",
		)
		registry.register_modifier(coin_id, "classic", "vanilla:classic", func(entity: Entity):
			entity.add_child(CurrencyMovementComponent.new())
		)
	#endregion

	#region 钉耙
	registry.register_scene_path("rake", "res://vanilla/global/shared_content/rake/rake.tscn", "board_object")
	registry.register_modifier("rake", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
		entity.add_child(RakeComponent.new())
	)
	#endregion

	#region 小推车
	registry.register_scene_path("lawn_mower", "res://vanilla/global/shared_content/lawn_mower/lawn_mower.tscn", "board_object")

	registry.register_modifier("lawn_mower", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	registry.register_scene_path(
		"pool_cleaner",
		"res://vanilla/global/shared_content/pool_cleaner/pool_cleaner.tscn",
		"board_object",
	)
	registry.register_modifier("pool_cleaner", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 屋顶清洁车
	registry.register_scene_path("roof_cleaner", "res://vanilla/global/shared_content/roof_cleaner/roof_cleaner.tscn", "board_object")
	registry.register_modifier("roof_cleaner", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
		var geometry_comp := BoxGeometryComponent.new()
		var box := (entity as RoofCleaner).trigger_box
		geometry_comp.initialize({"offset_3d": box.get_center(), "half_extents": box.get_half_extents()})
		entity.add_child(geometry_comp)
	)
	#endregion

	#region 墓碑
	registry.register_scene_path("tombstone", "res://vanilla/global/shared_content/tombstone/tombstone.tscn", "board_object")

	registry.register_modifier("tombstone", "classic", "vanilla:classic", func(entity: Entity): entity.add_child(Position3DComponent.new()))
	#endregion

	#region 弹坑
	registry.register_scene_path("crater", "res://vanilla/global/shared_content/crater/crater.tscn", "board_object")

	registry.register_modifier("crater", "classic", "vanilla:classic", func(entity: Entity): entity.add_child(Position3DComponent.new()))
	#endregion

	#region 冰道
	registry.register_scene_path("ice_road", "res://vanilla/global/shared_content/ice_road/ice_road.tscn", "board_object")
	#endregion

	#region 放置的梯子
	registry.register_scene_path("placed_ladder", "res://vanilla/global/shared_content/ladder/ladder.tscn", "board_object")

	registry.register_modifier("placed_ladder", "classic", "vanilla:classic", func(ladder: Ladder):
		ladder.add_child(Position3DComponent.new())
	)
	#endregion

	#region 锤击命中
	registry.register_scene_path(&"whack_pow", "res://vanilla/global/shared_content/whack_pow/whack_pow.tscn", &"effect")
	#endregion

	#region 墓碑升起
	registry.register_scene_path("tombstone_rise", "res://vanilla/global/shared_content/tombstone/tombstone_rise/tombstone_rise.tscn", "effect")
	registry.register_scene_path("zombie_rise", "res://vanilla/entities/zombies/zombie_rise/zombie_rise.tscn", "effect")
	registry.register_scene_path("whack_zombie_rise", "res://vanilla/global/shared_content/whack_zombie_rise/whack_zombie_rise.tscn", "effect")
	registry.register_scene_path("dancer_rise", "res://vanilla/entities/zombies/backup_dancer/dancer_rise/dancer_rise.tscn", "effect")
	#endregion

	#region 普通僵尸手臂
	registry.register_scene_path("normal_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/normal_zombie_arm/normal_zombie_arm.tscn", "debris")

	registry.register_modifier("normal_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 普通僵尸头颅
	registry.register_scene_path("normal_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/normal_zombie_head/normal_zombie_head.tscn", "debris")

	registry.register_modifier("normal_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 撑杆僵尸手臂
	registry.register_scene_path("pole_vaulting_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/pole_vaulting_zombie_arm/pole_vaulting_zombie_arm.tscn", "debris")

	registry.register_modifier("pole_vaulting_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 撑杆僵尸头颅
	registry.register_scene_path("pole_vaulting_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/pole_vaulting_zombie_head/pole_vaulting_zombie_head.tscn", "debris")

	registry.register_modifier("pole_vaulting_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 橄榄球僵尸手臂
	registry.register_scene_path("football_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/football_zombie_arm/football_zombie_arm.tscn", "debris")
	registry.register_modifier("football_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 橄榄球僵尸头颅
	registry.register_scene_path("football_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/football_zombie_head/football_zombie_head.tscn", "debris")
	registry.register_modifier("football_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 橄榄球头盔
	registry.register_scene_path("zombie_football_helmet", "res://vanilla/global/shared_content/zombie_drop_items/zombie_football_helmet/zombie_football_helmet.tscn", "debris")
	registry.register_modifier("zombie_football_helmet", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 路障
	registry.register_scene_path("zombie_traffic_cone", "res://vanilla/global/shared_content/zombie_drop_items/zombie_traffic_cone/zombie_traffic_cone.tscn", "debris")

	registry.register_modifier("zombie_traffic_cone", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 铁桶
	registry.register_scene_path("zombie_pail", "res://vanilla/global/shared_content/zombie_drop_items/zombie_pail/zombie_pail.tscn", "debris")

	registry.register_modifier("zombie_pail", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 铁栅门
	registry.register_scene_path("zombie_screen_door", "res://vanilla/global/shared_content/zombie_drop_items/zombie_screen_door/zombie_screen_door.tscn", "debris")

	registry.register_modifier("zombie_screen_door", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 僵尸旗帜
	registry.register_scene_path("zombie_flag", "res://vanilla/global/shared_content/zombie_drop_items/zombie_flag/zombie_flag.tscn", "debris")

	registry.register_modifier("zombie_flag", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 报纸
	registry.register_scene_path("zombie_newspaper", "res://vanilla/global/shared_content/zombie_drop_items/zombie_newspaper/zombie_newspaper.tscn", "debris")

	registry.register_modifier("zombie_newspaper", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 读报僵尸手臂
	registry.register_scene_path("newspaper_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/newspaper_zombie_arm/newspaper_zombie_arm.tscn", "debris")

	registry.register_modifier("newspaper_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 读报僵尸头颅
	registry.register_scene_path("newspaper_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/newspaper_zombie_head/newspaper_zombie_head.tscn", "debris")

	registry.register_modifier("newspaper_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 读报僵尸眼镜
	registry.register_scene_path("newspaper_zombie_glasses", "res://vanilla/global/shared_content/zombie_drop_items/newspaper_zombie_glasses/newspaper_zombie_glasses.tscn", "debris")

	registry.register_modifier("newspaper_zombie_glasses", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 僵尸灰烬
	registry.register_scene_path("zomboni_charred", "res://vanilla/entities/zombies/charred/zomboni_charred/zomboni_charred.tscn", "debris")
	registry.register_modifier("zomboni_charred", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	registry.register_scene_path("catapult_charred", "res://vanilla/entities/zombies/charred/catapult_charred/catapult_charred.tscn", "debris")
	registry.register_modifier("catapult_charred", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	registry.register_scene_path("digger_charred", "res://vanilla/entities/zombies/charred/digger_charred/digger_charred.tscn", "debris")
	registry.register_modifier("digger_charred", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	registry.register_scene_path("zombie_charred", "res://vanilla/entities/zombies/charred/zombie_charred/zombie_charred.tscn", "debris")

	registry.register_modifier("zombie_charred", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 冰车烟雾
	registry.register_scene_path("zomboni_smoke", "res://vanilla/entities/zombies/zomboni/zomboni_smoke/zomboni_smoke.tscn", "effect")
	#endregion

	#region 冰车轮胎
	registry.register_scene_path("zomboni_tire", "res://vanilla/entities/zombies/zomboni/zomboni_tire/zomboni_tire.tscn", "effect")
	#endregion

	#region 冰车爆炸
	registry.register_scene_path("zomboni_explosion", "res://vanilla/entities/zombies/zomboni/zomboni_explosion/zomboni_explosion.tscn", "effect")
	#endregion

	#region 豌豆命中特效
	registry.register_scene_path("pea_splat", "res://vanilla/entities/projectiles/pea/pea_splat/pea_splat.tscn", "effect")
	#endregion

	#region 寒冰豌豆命中特效
	registry.register_scene_path("frozen_pea_splat", "res://vanilla/entities/projectiles/frozen_pea/frozen_pea_splat/frozen_pea_splat.tscn", "effect")
	#endregion

	#region 玉米粒命中特效
	registry.register_scene_path("kernel_splat", "res://vanilla/entities/projectiles/kernel/kernel_splat/kernel_splat.tscn", "effect")
	#endregion

	#region 卷心菜命中特效
	registry.register_scene_path("cabbage_splat", "res://vanilla/entities/projectiles/cabbage/cabbage_splat/cabbage_splat.tscn", "effect")
	#endregion

	#region 黄油命中特效
	registry.register_scene_path("butter_splat", "res://vanilla/entities/projectiles/butter/butter_splat/butter_splat.tscn", "effect")
	#endregion

	#region 孢子命中特效
	registry.register_scene_path("puff_splat", "res://vanilla/entities/projectiles/puff/puff_splat/puff_splat.tscn", "effect")
	#endregion

	#region 星星命中特效
	registry.register_scene_path("star_splat", "res://vanilla/entities/projectiles/star/star_splat/star_splat.tscn", "effect")
	#endregion

	#region 西瓜命中特效
	registry.register_scene_path("melon_impact", "res://vanilla/entities/projectiles/melon/melon_impact/melon_impact.tscn", "effect")
	#endregion

	#region 冰西瓜命中特效
	registry.register_scene_path("frozen_melon_impact", "res://vanilla/entities/projectiles/frozen_melon/frozen_melon_impact/frozen_melon_impact.tscn", "effect")
	#endregion

	#region 小鬼灰烬
	registry.register_scene_path("imp_charred", "res://vanilla/entities/zombies/charred/imp_charred/imp_charred.tscn", "debris")
	registry.register_modifier("imp_charred", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 巨人灰烬
	registry.register_scene_path("gargantuar_charred", "res://vanilla/entities/zombies/charred/gargantuar_charred/gargantuar_charred.tscn", "debris")
	registry.register_modifier("gargantuar_charred", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)
	#endregion

	#region 忧郁菇烟雾
	registry.register_scene_path("gloom_cloud", "res://vanilla/entities/plants/gloom_shroom/gloom_cloud.tscn", "effect")
	#endregion

	#region 玉米加农炮爆炸粒子
	registry.register_scene_path("popcorn_splash", "res://vanilla/entities/projectiles/corn_cob/popcorn_splash/popcorn_splash.tscn", "effect")
	#endregion

	#region 爆炸焦痕
	registry.register_scene_path("blast_mark", "res://vanilla/entities/projectiles/corn_cob/blast_mark/blast_mark.tscn", "effect")
	#endregion

	#region 坚果轻度受损碎屑
	registry.register_scene_path("wallnut_eat_small", "res://vanilla/entities/plants/wallnut/wallnut_eat_small/wallnut_eat_small.tscn", "effect")
	#endregion

	#region 坚果重度受损碎屑
	registry.register_scene_path("wallnut_eat_large", "res://vanilla/entities/plants/wallnut/wallnut_eat_large/wallnut_eat_large.tscn", "effect")
	#endregion

	#region 高坚果阻挡特效
	registry.register_scene_path("tallnut_block", "res://vanilla/entities/plants/tallnut/tallnut_block/tallnut_block.tscn", "effect")
	#endregion

	#region 土豆雷爆炸
	registry.register_scene_path("potato_mine_explosion", "res://vanilla/entities/plants/potato_mine/potato_mine_explosion/potato_mine_explosion.tscn", "effect")
	#endregion

	#region 种植粒子
	registry.register_scene_path("planting_particle", "res://vanilla/global/shared_content/planting_particle/planting_particle.tscn", "effect")
	#endregion

	#region 水面种植粒子
	registry.register_scene_path("planting_pool_particle", "res://vanilla/global/shared_content/planting_pool_particle/planting_pool_particle.tscn", "effect")
	#endregion

	#region 入水水花
	registry.register_scene_path("splash", "res://vanilla/global/shared_content/splash/splash.tscn", "effect")
	#endregion

	#region 寒冰射手枪口烟雾
	registry.register_scene_path("snow_pea_puff", "res://vanilla/entities/plants/snow_pea/snow_pea_puff/snow_pea_puff.tscn", "effect")
	#endregion

	#region 小喷菇枪口烟雾
	registry.register_scene_path("puff_shroom_muzzle", "res://vanilla/entities/plants/puff_shroom/puff_shroom_muzzle/puff_shroom_muzzle.tscn", "effect")
	#endregion

	#region 大喷菇烟雾
	registry.register_scene_path("fume_cloud", "res://vanilla/entities/plants/fume_shroom/fume_cloud/fume_cloud.tscn", "effect")
	#endregion

	#region 缠绕水草抓取效果
	registry.register_scene_path("tangle_kelp_grab", "res://vanilla/entities/plants/tangle_kelp/tangle_kelp_grab/tangle_kelp_grab.tscn", "effect")
	#endregion

	#region 墓碑吞噬碎屑
	registry.register_scene_path("grave_buster_debris", "res://vanilla/entities/plants/grave_buster/grave_buster_debris/grave_buster_debris.tscn", "effect")
	#endregion

	#region 墓碑吞噬者消失
	registry.register_scene_path("grave_buster_die", "res://vanilla/entities/plants/grave_buster/grave_buster_die/grave_buster_die.tscn", "effect")
	#endregion

	#region 毁灭菇爆炸
	registry.register_scene_path("doom", "res://vanilla/entities/plants/doom_shroom/doom/doom.tscn", "effect")
	#endregion

	#region 冰冻解除
	registry.register_scene_path("ice_trap_release", "res://vanilla/global/shared_content/ice_trap_character/ice_trap_release/ice_trap_release.tscn", "effect")
	#endregion

	#region 冰冻覆盖
	registry.register_scene_path("ice_trap", "res://vanilla/entities/plants/ice_shroom/ice_trap/ice_trap.tscn", "effect")
	#endregion

	#region 魅惑标记
	registry.register_scene_path("mind_control", "res://vanilla/entities/plants/hypno_shroom/mind_control/mind_control.tscn", "effect")
	#endregion

	#region 模仿者变身烟雾
	registry.register_scene_path("imitater_morph", "res://vanilla/entities/plants/imitater/imitater_morph/imitater_morph.tscn", "effect")
	#endregion

	#region 爆炸文字
	registry.register_scene_path("powie", "res://vanilla/entities/plants/cherry_bomb/powie/powie.tscn", "effect")
	#endregion

	#region 窝瓜扬尘
	registry.register_scene_path("squash_dust", "res://vanilla/entities/plants/squash/squash_dust/squash_dust.tscn", "effect")
	#endregion

	#region 路灯花光照
	registry.register_scene_path("lantern_shine", "res://vanilla/entities/plants/plantern/lantern_shine/lantern_shine.tscn", "effect")
	#endregion

	#region 特殊僵尸附属效果
	registry.register_scene_path("catapult_explosion", "res://vanilla/entities/zombies/catapult_zombie/catapult_explosion/catapult_explosion.tscn", "effect")
	registry.register_scene_path("jack_explode", "res://vanilla/entities/zombies/jack_in_the_box_zombie/jack_explode/jack_explode.tscn", "effect")
	registry.register_scene_path("mower_cloud", "res://vanilla/global/shared_content/mower_cloud/MowerCloud.tscn", "effect")
	registry.register_scene_path("digger_tunnel", "res://vanilla/entities/zombies/digger_zombie/digger_tunnel/digger_tunnel.tscn", "effect")
	registry.register_scene_path("digger_rise", "res://vanilla/entities/zombies/digger_zombie/digger_rise/digger_rise.tscn", "effect")
	#endregion

	registry.register_scene_path("dancing_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/dancing_zombie_arm/dancing_zombie_arm.tscn", "debris")

	registry.register_modifier("dancing_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("dancing_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/dancing_zombie_head/dancing_zombie_head.tscn", "debris")

	registry.register_modifier("dancing_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("backup_dancer_arm", "res://vanilla/global/shared_content/zombie_drop_items/backup_dancer_arm/backup_dancer_arm.tscn", "debris")

	registry.register_modifier("backup_dancer_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("backup_dancer_head", "res://vanilla/global/shared_content/zombie_drop_items/backup_dancer_head/backup_dancer_head.tscn", "debris")

	registry.register_modifier("backup_dancer_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("snorkel_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/snorkel_zombie_arm/snorkel_zombie_arm.tscn", "debris")

	registry.register_modifier("snorkel_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("snorkel_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/snorkel_zombie_head/snorkel_zombie_head.tscn", "debris")

	registry.register_modifier("snorkel_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("dolphin_rider_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/dolphin_rider_zombie_arm/dolphin_rider_zombie_arm.tscn", "debris")

	registry.register_modifier("dolphin_rider_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("dolphin_rider_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/dolphin_rider_zombie_head/dolphin_rider_zombie_head.tscn", "debris")

	registry.register_modifier("dolphin_rider_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("jack_in_the_box_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/jack_in_the_box_zombie_arm/jack_in_the_box_zombie_arm.tscn", "debris")

	registry.register_modifier("jack_in_the_box_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("jack_in_the_box_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/jack_in_the_box_zombie_head/jack_in_the_box_zombie_head.tscn", "debris")

	registry.register_modifier("jack_in_the_box_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("bobsled_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/bobsled_zombie_arm/bobsled_zombie_arm.tscn", "debris")

	registry.register_modifier("bobsled_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("bobsled_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/bobsled_zombie_head/bobsled_zombie_head.tscn", "debris")

	registry.register_modifier("bobsled_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("digger_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/digger_zombie_arm/digger_zombie_arm.tscn", "debris")

	registry.register_modifier("digger_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("digger_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/digger_zombie_head/digger_zombie_head.tscn", "debris")

	registry.register_modifier("digger_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("pogo_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/pogo_zombie_arm/pogo_zombie_arm.tscn", "debris")

	registry.register_modifier("pogo_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("pogo_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/pogo_zombie_head/pogo_zombie_head.tscn", "debris")

	registry.register_modifier("pogo_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("zombie_yeti_arm", "res://vanilla/global/shared_content/zombie_drop_items/zombie_yeti_arm/zombie_yeti_arm.tscn", "debris")

	registry.register_modifier("zombie_yeti_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("zombie_yeti_head", "res://vanilla/global/shared_content/zombie_drop_items/zombie_yeti_head/zombie_yeti_head.tscn", "debris")

	registry.register_modifier("zombie_yeti_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("balloon_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/balloon_zombie_arm/balloon_zombie_arm.tscn", "debris")

	registry.register_modifier("balloon_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("balloon_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/balloon_zombie_head/balloon_zombie_head.tscn", "debris")

	registry.register_modifier("balloon_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("ladder_zombie_arm", "res://vanilla/global/shared_content/zombie_drop_items/ladder_zombie_arm/ladder_zombie_arm.tscn", "debris")

	registry.register_modifier("ladder_zombie_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("ladder_zombie_head", "res://vanilla/global/shared_content/zombie_drop_items/ladder_zombie_head/ladder_zombie_head.tscn", "debris")

	registry.register_modifier("ladder_zombie_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("imp_arm", "res://vanilla/global/shared_content/zombie_drop_items/imp_arm/imp_arm.tscn", "debris")

	registry.register_modifier("imp_arm", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("imp_head", "res://vanilla/global/shared_content/zombie_drop_items/imp_head/imp_head.tscn", "debris")

	registry.register_modifier("imp_head", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("zombie_headlight", "res://vanilla/global/shared_content/zombie_drop_items/zombie_headlight/zombie_headlight.tscn", "debris")
	registry.register_modifier("zombie_headlight", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("zombie_ladder", "res://vanilla/global/shared_content/zombie_drop_items/zombie_ladder/zombie_ladder.tscn", "debris")
	registry.register_modifier("zombie_ladder", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("balloon_zombie_hat", "res://vanilla/global/shared_content/zombie_drop_items/balloon_zombie_hat/balloon_zombie_hat.tscn", "debris")
	registry.register_modifier("balloon_zombie_hat", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

	registry.register_scene_path("balloon_zombie_propeller", "res://vanilla/global/shared_content/zombie_drop_items/balloon_zombie_propeller/balloon_zombie_propeller.tscn", "debris")
	registry.register_modifier("balloon_zombie_propeller", "classic", "vanilla:classic", func(entity: Entity):
		entity.add_child(Position3DComponent.new())
	)

func _register_cards() -> void:
	card_manager = CardManager.new()
	var plants := [
		[&"peashooter", 100, 7.5, "豌豆射手", "向敌人射出豌豆"], [&"sunflower", 50, 7.5, "向日葵", "提供你额外的阳光"],
		[&"cherry_bomb", 150, 50.0, "樱桃炸弹", "炸掉一定区域内的所有僵尸"], [&"wallnut", 50, 30.0, "坚果墙", "阻碍僵尸前进, 并保护你其他的植物"],
		[&"potato_mine", 25, 30.0, "土豆雷", "敌人接触后爆炸, 但需要时间安放"], [&"snow_pea", 175, 7.5, "寒冰射手", "寒冰射手可造成伤害, 同时又有减速效果"],
		[&"chomper", 150, 7.5, "大嘴花", "能一口气吞下一只僵尸, 但处于咀嚼状态中十分脆弱"], [&"repeater", 200, 7.5, "双发射手", "一次发射两颗豌豆"],
		[&"puff_shroom", 0, 7.5, "小喷菇", "向敌人发射短程孢子"], [&"sun_shroom", 25, 7.5, "阳光菇", "开始提供少量的阳光, 一段时间后提供正常量的阳光"],
		[&"fume_shroom", 75, 7.5, "大喷菇", "喷射可以穿过门板的气液"], [&"grave_buster", 75, 7.5, "墓碑吞噬者", "把它种在墓碑上用来吞噬墓碑"],
		[&"hypno_shroom", 75, 30.0, "魅惑菇", "让一只僵尸为你作战"], [&"scaredy_shroom", 25, 7.5, "胆小菇", "远程射手, 但敌人靠近时会蜷缩不动"],
		[&"ice_shroom", 75, 50.0, "寒冰菇", "暂时使画面里的所有敌人停止行动"], [&"doom_shroom", 125, 50.0, "毁灭菇", "造成大规模的伤害, 但会在原地留下一个坑, 坑中无法种植物"],
		[&"lilypad", 25, 7.5, "睡莲", "使你能够将非水生植物种在上面"], [&"squash", 50, 30.0, "窝瓜", "压扁接近的僵尸"],
		[&"threepeater", 325, 7.5, "三线射手", "一次射出三行的豌豆"], [&"tangle_kelp", 25, 30.0, "缠绕海草", "可以将僵尸拉入水底的水生植物"],
		[&"jalapeno", 125, 50.0, "火爆辣椒", "消灭整行的敌人"], [&"spikeweed", 100, 7.5, "地刺", "扎破轮胎, 也能伤害走在上面的僵尸"],
		[&"torchwood", 175, 7.5, "火炬树桩", "通过火炬树桩的豌豆将变为火球"], [&"tallnut", 125, 30.0, "高坚果", "不会被跳过的坚实壁垒"],
		[&"sea_shroom", 0, 30.0, "海蘑菇", "发射短距离孢子的水生植物"], [&"plantern", 25, 30.0, "路灯花", "照亮一片区域, 让玩家可以看穿战场迷雾"],
		[&"cactus", 125, 7.5, "仙人掌", "能发射刺穿气球的子弹"], [&"blover", 100, 7.5, "三叶草", "能吹走所有气球和迷雾"],
		[&"split_pea", 125, 7.5, "裂荚射手", "前后双向发射豌豆"], [&"starfruit", 125, 7.5, "杨桃", "向五个方向发射小杨桃"],
		[&"pumpkin", 125, 30.0, "南瓜头", "能保护种在里面的植物"], [&"magnet_shroom", 100, 7.5, "磁力菇", "将铁桶, 其他金属物品从僵尸身上移除"],
		[&"cabbage_pult", 100, 7.5, "卷心菜投手", "向敌人投掷卷心菜"], [&"flower_pot", 25, 7.5, "花盆", "可以让植物栽种在屋顶上"],
		[&"kernel_pult", 100, 7.5, "玉米投手", "向敌人投掷玉米粒或黄油"], [&"coffee_bean", 75, 7.5, "咖啡豆", "唤醒在白天里睡觉的蘑菇类植物"],
		[&"garlic", 50, 7.5, "大蒜", "将僵尸赶到其它的横行"], [&"umbrella_leaf", 100, 7.5, "叶子保护伞", "保护邻近的植物, 免受蹦极僵尸和投石车僵尸的攻击"],
		[&"marigold", 50, 30.0, "金盏花", "提供金币和银币"], [&"melon_pult", 300, 7.5, "西瓜投手", "可以对成群的僵尸们造成巨大伤害"],
		[&"gatling_pea", 250, 50.0, "机枪射手", "一次发射四颗豌豆 (需要双发射手)"],
		[&"twin_sunflower", 150, 50.0, "双子向日葵", "一次补给向日葵两倍的阳光量(需要向日葵)"],
		[&"gloom_shroom", 150, 50.0, "忧郁蘑菇", "围绕自身释放大量烟雾(需要大喷菇)"],
		[&"cattail", 225, 50.0, "香蒲", "攻击任何线上的僵尸以及气球僵尸(需要睡莲)"],
		[&"winter_melon", 200, 50.0, "“冰”瓜", "能对成群的僵尸造成巨大伤害, 具有减速效果 (需要西瓜投手)"],
		[&"gold_magnet", 50, 50.0, "吸金磁", "帮你收集硬币和钻石 (需要磁力菇)"],
		[&"spikerock", 125, 50.0, "地刺王", "能扎破多个轮胎, 并伤害经过上面的僵尸, (需要地刺)"],
		[&"cob_cannon", 500, 50.0, "玉米加农炮", "点击发射致命的玉米棒 (需要2个玉米投手)"],
	]
	var arrangement: Dictionary[int, StringName] = {}
	for index in plants.size():
		var row: Array = plants[index]
		var id: StringName = row[0]
		var folder := "lily_pad" if id == &"lilypad" else String(id)
		card_manager.register_plant_card(id, load("res://vanilla/entities/plants/%s/%s_card.tscn" % [folder, id]), row[3], row[4])
		var initial_cooldown := 35.0 if row[2] == 50.0 else (20.0 if row[2] == 30.0 else 0.0)
		card_manager.register_modifier(id, &"classic", &"vanilla:classic", _configure_card.bind(id, row[1], row[2], initial_cooldown))
		arrangement[index] = id
	card_manager.register_default_arrangement(arrangement)
	card_manager.register_plant_card(&"imitater", load("res://vanilla/entities/plants/imitater/imitater_card.tscn"), "模仿者", "让玩家能使用两份相同的植物, 分别计算冷却时间.")
	card_manager.register_modifier(&"imitater", &"classic", &"vanilla:classic",
		_configure_card.bind(&"imitater", 0, 0.0))
	# 保龄球卡牌指定坚果实体的装配情境。
	card_manager.register_plant_card(&"explode_o_nut",
		load("res://vanilla/entities/plants/wallnut/explode_o_nut_card.tscn"), "爆炸坚果", "僵尸接近后爆炸")
	card_manager.register_modifier(&"wallnut", &"wallnut_bowling", &"vanilla:wallnut_bowling_card",
		_configure_bowling_card.bind(&"wallnut_bowling"))
	card_manager.register_modifier(&"explode_o_nut", &"wallnut_bowling", &"vanilla:explode_o_nut_card",
		_configure_bowling_card.bind(&"explode_o_nut"))


# 图鉴在实体和卡片之后注册，确保所有条目引用都能立即验证。
func _register_store() -> void:
	var item: StoreManager.Item

	item = StoreManager.Item.new()
	item.id = &"packet_upgrade"
	item.scene = preload("res://vanilla/scenes/store/items/packet_upgrade/packet_upgrade.tscn")
	item.display_name = "种子槽升级"
	item.description = "额外的植物槽，将让你在每关可选%d种植物！"
	item.cost = 750
	item.max_owned = 4
	item.price_resolver = func(profile: PlayerProfile) -> int:
		match int(profile.unlocks.get(&"packet_upgrade", 0)):
			0: return 750
			1: return 5000
			2: return 20000
			_: return 80000
	item.owned_count_getter = func(profile: PlayerProfile) -> int:
		return int(profile.unlocks.get(&"packet_upgrade", 0))
	item.purchase_effect = func(profile: PlayerProfile) -> Callable:
		profile.unlocks[&"packet_upgrade"] = int(profile.unlocks.get(&"packet_upgrade", 0)) + 1
		return Callable()
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"pool_cleaner"
	item.scene = preload("res://vanilla/scenes/store/items/pool_cleaner/pool_cleaner.tscn")
	item.display_name = "泳池清洁车"
	item.description = "这辆池塘清洁车，能用来提高池塘的防御等级！"
	item.cost = 1000
	item.owned_count_getter = _get_store_unlock_count.bind(&"pool_cleaner")
	item.purchase_effect = _purchase_store_unlock.bind(&"pool_cleaner", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"rake"
	item.scene = preload("res://vanilla/scenes/store/items/rake/rake.tscn")
	item.display_name = "钉耙"
	item.description = "这把草耙能送第一只僵尸归西！"
	item.cost = 200
	item.purchase_amount = 3
	item.max_owned = 3
	item.owned_count_getter = func(profile: PlayerProfile) -> int: return profile.rake_uses
	item.purchase_effect = _purchase_rake.bind(item.purchase_amount)
	item.purchase_effect = _purchase_store_unlock.bind(&"rake", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"roof_cleaner"
	item.scene = preload("res://vanilla/scenes/store/items/roof_cleaner/roof_cleaner.tscn")
	item.display_name = "屋顶清洁车"
	item.description = "这辆屋顶推车，能加强屋顶的防御强度！"
	item.cost = 3000
	item.visibility_condition = _after_level(42)
	item.owned_count_getter = _get_store_unlock_count.bind(&"roof_cleaner")
	item.purchase_effect = _purchase_store_unlock.bind(&"roof_cleaner", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"gatling_pea"
	item.display_name = "机枪射手"
	item.description = "把这些种在你的双发射手上，把它变成机枪射手！机枪射手一次能射出4颗豌豆！"
	item.cost = 5000
	item.scene = preload("res://vanilla/scenes/store/items/gatling_pea/gatling_pea.tscn")
	item.owned_count_getter = _get_store_unlock_count.bind(&"gatling_pea")
	item.purchase_effect = _purchase_store_unlock.bind(&"gatling_pea", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"twin_sunflower"
	item.display_name = "双子向日葵"
	item.description = "把这些种在你的向日葵上，把它变成双生向日葵！双生向日葵提供的阳光，是向日葵的2倍！"
	item.cost = 5000
	item.scene = preload("res://vanilla/scenes/store/items/twin_sunflower/twin_sunflower.tscn")
	item.owned_count_getter = _get_store_unlock_count.bind(&"twin_sunflower")
	item.purchase_effect = _purchase_store_unlock.bind(&"twin_sunflower", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"gloom_shroom"
	item.display_name = "忧郁菇"
	item.description = "把这些种在你的大喷菇上，把它变成忧郁菇！忧郁菇能在小范围内做迅速的攻击！"
	item.cost = 7500
	item.scene = preload("res://vanilla/scenes/store/items/gloom_shroom/gloom_shroom.tscn")
	item.visibility_condition = _after_level(35)
	item.owned_count_getter = _get_store_unlock_count.bind(&"gloom_shroom")
	item.purchase_effect = _purchase_store_unlock.bind(&"gloom_shroom", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"cattail"
	item.display_name = "香蒲"
	item.description = "把这些种在你的睡莲上，把它变成香蒲！香蒲能攻击任何一条线路，而且能打下气球僵尸！"
	item.cost = 10000
	item.scene = preload("res://vanilla/scenes/store/items/cattail/cattail.tscn")
	item.visibility_condition = _after_level(35)
	item.owned_count_getter = _get_store_unlock_count.bind(&"cattail")
	item.purchase_effect = _purchase_store_unlock.bind(&"cattail", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"spikerock"
	item.display_name = "钢地刺"
	item.description = "把这些种在你的地刺上，把它变成地刺王！地刺王有着2倍的攻击力，且非常耐用！"
	item.cost = 7500
	item.scene = preload("res://vanilla/scenes/store/items/spikerock/spikerock.tscn")
	item.visibility_condition = _after_level(41)
	item.owned_count_getter = _get_store_unlock_count.bind(&"spikerock")
	item.purchase_effect = _purchase_store_unlock.bind(&"spikerock", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"gold_magnet"
	item.display_name = "吸金磁"
	item.description = "把这些种在你的磁力菇上，把它变成吸金磁！吸金磁帮助你收集金币和钻石！"
	item.cost = 3000
	item.scene = preload("res://vanilla/scenes/store/items/gold_magnet/gold_magnet.tscn")
	item.visibility_condition = _after_level(41)
	item.owned_count_getter = _get_store_unlock_count.bind(&"gold_magnet")
	item.purchase_effect = _purchase_store_unlock.bind(&"gold_magnet", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"winter_melon"
	item.display_name = "冰西瓜"
	item.description = "把这些种在你的西瓜投手上，把它变成“冰瓜”！“冰瓜”有很高的攻击力，而且能让附近僵尸慢下来！"
	item.cost = 10000
	item.scene = preload("res://vanilla/scenes/store/items/winter_melon/winter_melon.tscn")
	item.visibility_condition = func(profile: PlayerProfile) -> bool:
		return profile.finished_adventure_count > 0
	item.owned_count_getter = _get_store_unlock_count.bind(&"winter_melon")
	item.purchase_effect = _purchase_store_unlock.bind(&"winter_melon", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"cob_cannon"
	item.display_name = "玉米加农炮"
	item.description = "把这些种在你的玉米投手上，把它变成玉米加农炮！点击一个玉米加农炮，发动致命的攻击！"
	item.cost = 20000
	item.scene = preload("res://vanilla/scenes/store/items/cob_cannon/cob_cannon.tscn")
	item.visibility_condition = func(profile: PlayerProfile) -> bool:
		return profile.finished_adventure_count > 0
	item.owned_count_getter = _get_store_unlock_count.bind(&"cob_cannon")
	item.purchase_effect = _purchase_store_unlock.bind(&"cob_cannon", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"imitater"
	item.display_name = "模仿者"
	item.description = "这个模仿者，让你在游戏中，会拥有两个相同的植物！"
	item.cost = 30000
	item.scene = preload("res://vanilla/scenes/store/items/imitater/imitater.tscn")
	item.visibility_condition = func(profile: PlayerProfile) -> bool:
		return profile.finished_adventure_count > 0
	item.owned_count_getter = _get_store_unlock_count.bind(&"imitater")
	item.purchase_effect = _purchase_store_unlock.bind(&"imitater", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"first_aid"
	item.scene = preload("res://vanilla/scenes/store/items/first_aid/first_aid.tscn")
	item.display_name = "坚果包扎术"
	item.description = "坚果包扎术，能治愈你的受伤的坚果墙！对高坚果和南瓜头同样有效！"
	item.cost = 2000
	item.visibility_condition = func(profile: PlayerProfile) -> bool:
		return profile.finished_adventure_count > 0
	item.owned_count_getter = _get_store_unlock_count.bind(&"first_aid")
	item.purchase_effect = _purchase_store_unlock.bind(&"first_aid", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	var potted_marigold_scene := preload("res://vanilla/scenes/store/items/potted_marigold/potted_marigold.tscn")
	item = StoreManager.Item.new()
	item.id = &"potted_marigold_1"
	item.scene = potted_marigold_scene
	item.display_name = "盆栽金盏花"
	item.description = "这株金盏花芽种在你的禅境花园了！记得把它培养成熟，它会丰厚地回报你的！"
	item.cost = 2500
	item.unlock_condition = func(profile: PlayerProfile) -> bool: return profile.finished_adventure_count > 0
	item.max_owned = -1
	item.sold_out_condition = PottedMarigold.is_sold_out.bind(item.id)
	item.purchase_effect = PottedMarigold.grant.bind(item.id)
	item.purchase_effect = _purchase_store_unlock.bind(&"potted_marigold_1", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"potted_marigold_2"
	item.scene = potted_marigold_scene
	item.display_name = "盆栽金盏花"
	item.description = "这株金盏花芽种在你的禅境花园了！记得把它培养成熟，它会丰厚地回报你的！"
	item.cost = 2500
	item.unlock_condition = func(profile: PlayerProfile) -> bool: return profile.finished_adventure_count > 0
	item.max_owned = -1
	item.sold_out_condition = PottedMarigold.is_sold_out.bind(item.id)
	item.purchase_effect = PottedMarigold.grant.bind(item.id)
	item.purchase_effect = _purchase_store_unlock.bind(&"potted_marigold_2", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"potted_marigold_3"
	item.scene = potted_marigold_scene
	item.display_name = "盆栽金盏花"
	item.description = "这株金盏花芽种在你的禅境花园了！记得把它培养成熟，它会丰厚地回报你的！"
	item.cost = 2500
	item.unlock_condition = func(profile: PlayerProfile) -> bool: return profile.finished_adventure_count > 0
	item.max_owned = -1
	item.sold_out_condition = PottedMarigold.is_sold_out.bind(item.id)
	item.purchase_effect = PottedMarigold.grant.bind(item.id)
	item.purchase_effect = _purchase_store_unlock.bind(&"potted_marigold_3", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"gold_watering_can"
	item.scene = preload("res://vanilla/scenes/store/items/gold_watering_can/gold_watering_can.tscn")
	item.display_name = "黄金水壶"
	item.description = "黄金水壶，能让你一次浇灌四盆植物。"
	item.cost = 10000
	item.owned_count_getter = _get_store_unlock_count.bind(&"gold_watering_can")
	item.purchase_effect = _purchase_store_unlock.bind(&"gold_watering_can", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"fertilizer"
	item.scene = preload("res://vanilla/scenes/store/items/fertilizer/fertilizer.tscn")
	item.display_name = "肥料 ×5"
	item.description = "你禅境花园里的植物需要施肥！"
	item.cost = 750
	item.purchase_amount = 5
	item.max_owned = 20
	item.owned_count_getter = _get_garden_consumable_count.bind(item.id)
	item.purchase_effect = _purchase_garden_consumable.bind(item.id, item.purchase_amount)
	item.purchase_effect = _purchase_store_unlock.bind(&"fertilizer", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"bug_spray"
	item.scene = preload("res://vanilla/scenes/store/items/bug_spray/bug_spray.tscn")
	item.display_name = "杀虫剂 ×5"
	item.description = "禅境花园里的植物们，需要时不时的喷喷杀虫剂！这能让它们整天都开心。"
	item.cost = 1000
	item.purchase_amount = 5
	item.max_owned = 20
	item.owned_count_getter = _get_garden_consumable_count.bind(item.id)
	item.purchase_effect = _purchase_garden_consumable.bind(item.id, item.purchase_amount)
	item.purchase_effect = _purchase_store_unlock.bind(&"bug_spray", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"phonograph"
	item.scene = preload("res://vanilla/scenes/store/items/phonograph/phonograph.tscn")
	item.display_name = "留声机"
	item.description = "这台唱片机能让你放音乐。给植物听听吧！这会让它们整天都保持好心情！"
	item.cost = 15000
	item.owned_count_getter = _get_store_unlock_count.bind(&"phonograph")
	item.purchase_effect = _purchase_store_unlock.bind(&"phonograph", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"glove"
	item.scene = preload("res://vanilla/scenes/store/items/glove/glove.tscn")
	item.display_name = "园艺手套"
	item.description = "园艺手套可以移动花盆！"
	item.cost = 1000
	item.owned_count_getter = _get_store_unlock_count.bind(&"glove")
	item.purchase_effect = _purchase_store_unlock.bind(&"glove", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"mushroom_garden"
	item.scene = preload("res://vanilla/scenes/store/items/mushroom_garden/mushroom_garden.tscn")
	item.display_name = "蘑菇园"
	item.description = "蘑菇园能为你培植夜习性植物！"
	item.cost = 30000
	item.owned_count_getter = _get_store_unlock_count.bind(&"mushroom_garden")
	item.purchase_effect = _purchase_store_unlock.bind(&"mushroom_garden", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"aquarium_garden"
	item.scene = preload("res://vanilla/scenes/store/items/aquarium_garden/aquarium_garden.tscn")
	item.display_name = "水族馆"
	item.description = "水族馆能培植水生植物！"
	item.cost = 30000
	item.owned_count_getter = _get_store_unlock_count.bind(&"aquarium_garden")
	item.purchase_effect = _purchase_store_unlock.bind(&"aquarium_garden", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"wheel_barrow"
	item.scene = preload("res://vanilla/scenes/store/items/wheel_barrow/wheel_barrow.tscn")
	item.display_name = "手推车"
	item.description = "你会需要这辆推车在各类植物园之间搬运植物！"
	item.cost = 200
	item.unlock_condition = func(profile: PlayerProfile) -> bool:
		return (profile.unlocks.has(&"mushroom_garden")
			or profile.unlocks.has(&"aquarium_garden"))
	item.owned_count_getter = _get_store_unlock_count.bind(&"wheel_barrow")
	item.purchase_effect = _purchase_store_unlock.bind(&"wheel_barrow", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"stinky"
	item.scene = preload("res://vanilla/scenes/store/items/stinky/stinky.tscn")
	item.display_name = "蜗牛"
	item.description = "宠物蜗牛能帮你捡拾起植物园中掉落的金币！"
	item.cost = 3000
	item.owned_count_getter = _get_store_unlock_count.bind(&"stinky")
	item.purchase_effect = _purchase_store_unlock.bind(&"stinky", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"tree_of_wisdom"
	item.scene = preload("res://vanilla/scenes/store/items/tree_of_wisdom/tree_of_wisdom.tscn")
	item.display_name = "智慧树"
	item.description = "智慧树会告诉一些有关僵尸的秘密，只要你让它生长的足够高！"
	item.cost = 10000
	item.purchase_effect = func(profile: PlayerProfile) -> Callable:
		var previous_height := profile.tree_height
		profile.tree_height = 1
		return func() -> void: profile.tree_height = previous_height
	item.owned_count_getter = _get_store_unlock_count.bind(&"wisdom_tree")
	item.purchase_effect = _purchase_store_unlock.bind(&"wisdom_tree", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	item = StoreManager.Item.new()
	item.id = &"tree_food"
	item.scene = preload("res://vanilla/scenes/store/items/tree_food/tree_food.tscn")
	item.display_name = "智慧树肥料"
	item.description = "购买一些智慧树的肥料，喂它来使它长的高大魁梧！"
	item.cost = 2500
	item.max_owned = 10
	item.unlock_condition = func(profile: PlayerProfile) -> bool:
		return profile.unlocks.has(&"wisdom_tree") \
			and profile.completed_tutorials.get(&"tree_of_wisdom_intro", false)
	item.owned_count_getter = _get_garden_consumable_count.bind(item.id)
	item.purchase_effect = _purchase_garden_consumable.bind(item.id, item.purchase_amount)
	item.purchase_effect = _purchase_store_unlock.bind(&"tree_food", item.purchase_effect)
	store_manager.register_item(item, &"vanilla")

	# 原版页面保留独立边界，第二、四页末尾各留两个空位。
	store_manager.register_page(&"upgrades", [
		&"packet_upgrade", &"pool_cleaner", &"rake", &"roof_cleaner",
		&"gatling_pea", &"twin_sunflower", &"gloom_shroom", &"cattail",
	], &"vanilla")
	store_manager.register_page(&"advanced", [
		&"spikerock", &"gold_magnet", &"winter_melon", &"cob_cannon",
		&"imitater", &"first_aid",
	], &"vanilla", _after_level(42))
	store_manager.register_page(&"garden", [
		&"potted_marigold_1", &"potted_marigold_2", &"potted_marigold_3", &"gold_watering_can",
		&"fertilizer", &"bug_spray", &"phonograph", &"glove",
	], &"vanilla", _after_level(45))
	store_manager.register_page(&"garden_extra", [
		&"mushroom_garden", &"aquarium_garden", &"wheel_barrow", &"stinky",
		&"tree_of_wisdom", &"tree_food",
	], &"vanilla", func(profile: PlayerProfile) -> bool: return profile.finished_adventure_count > 0)

## 永久商品通过数量回调读取权益，商店本身不依赖解锁记录。
func _get_store_unlock_count(profile: PlayerProfile, unlock_id: StringName) -> int:
	return 1 if profile.unlocks.has(unlock_id) else 0


## 花园商品的数量与发放均使用花园库存，保存失败由商店调用回退。
func _get_garden_consumable_count(profile: PlayerProfile, tool_id: StringName) -> int:
	return profile.zen_garden.consumables.get(tool_id, 0)


func _purchase_garden_consumable(profile: PlayerProfile, tool_id: StringName, amount: int) -> Callable:
	var previous := profile.zen_garden.consumables.duplicate()
	profile.zen_garden.consumables[tool_id] = profile.zen_garden.consumables.get(tool_id, 0) + amount
	return func() -> void: profile.zen_garden.consumables = previous


## 购买钉耙增加剩余布置次数，存档失败时回退。
func _purchase_rake(profile: PlayerProfile, amount: int) -> Callable:
	var previous := profile.rake_uses
	profile.rake_uses += amount
	return func() -> void: profile.rake_uses = previous


## 商品回调发放解锁标记，并保留原商品的特殊发放。
func _purchase_store_unlock(profile: PlayerProfile, unlock_id: StringName, original_effect: Callable) -> Callable:
	var rollback := Callable()
	if original_effect.is_valid():
		rollback = original_effect.call(profile)
	profile.unlocks[unlock_id] = true
	return rollback


## 集中声明原版可解锁权益；库存、奖杯和通关事实不属于此目录。
func _register_unlock_items() -> void:
	for id: StringName in card_manager.get_default_arrangement().values():
		unlock_manager.register_unlock_item(id)
	for id in [
		&"imitater", &"shovel", &"carkeys", &"watering_can",
		&"minigames", &"puzzle", &"survival",
		&"pool_cleaner", &"roof_cleaner", &"first_aid",
		&"gold_watering_can", &"phonograph", &"glove", &"mushroom_garden",
		&"aquarium_garden", &"wheel_barrow", &"stinky",
		&"fertilizer", &"bug_spray", &"tree_food", &"chocolate", &"rake",
		&"potted_marigold_1", &"potted_marigold_2", &"potted_marigold_3",
	]:
		unlock_manager.register_unlock_item(id)
	unlock_manager.register_unlock_item(&"packet_upgrade", 4)
	unlock_manager.register_unlock_item(&"almanac", true, &"vanilla", func(profile: PlayerProfile) -> Callable:
		var previous := profile.almanac_unlock_all
		profile.almanac_unlock_all = true
		return func() -> void: profile.almanac_unlock_all = previous)
	unlock_manager.register_unlock_item(&"wisdom_tree", true, &"vanilla", func(profile: PlayerProfile) -> Callable:
		var previous := profile.tree_height
		profile.tree_height = maxi(profile.tree_height, 1)
		return func() -> void: profile.tree_height = previous)
	for id: StringName in survival_manager.definitions:
		unlock_manager.register_unlock_item(id)


func _register_almanac() -> void:
	almanac_manager = AlmanacManager.new()
	var data: Dictionary = TextSerializer.load_file("res://vanilla/global/ui/almanac/almanac_zh_cn.yaml")
	var report := AlmanacParser.parse(data)
	for entry in report.entries:
		LawnAlmanacRules.configure_entry(entry)
		almanac_manager.register_entry(entry)
	for addition in report.additions:
		almanac_manager.append_sections(addition.entry_id, addition.sections, addition.provider_id)
	for error in report.errors:
		push_error("图鉴原版内容：%s" % error)

func _register_achievements() -> void:
	achievement_manager = AchievementManager.new()
	var icons := preload("res://vanilla/scenes/start_menu/achievement_scene/images/acheesements_icons.png")
	var entries := [
		[&"vanilla:home_lawn_security", "庭院无忧", "完成冒险模式。"],
		[&"vanilla:nobel_peas_prize", "葵花宝典", "获得金向日葵奖杯。"],
		[&"vanilla:better_off_dead", "头脑风暴", "在“我是僵尸（无尽版）”中连续通过10关。"],
		[&"vanilla:china_shop", "瓷器太厚", "在“砸罐子（无尽版）”中连续通过15关。"],
		[&"vanilla:spudow", "土豆雷", "使用土豆雷炸死一只僵尸。"],
		[&"vanilla:explodonator", "火爆兄弟", "使用一颗樱桃炸弹炸死10只正常大小的僵尸。"],
		[&"vanilla:morticulturalist", "植物猎人", "收集全部49种植物，包括疯狂戴夫商店出售的植物。"],
		[&"vanilla:dont_pea_in_the_pool", "豌豆先生的假期", "不使用任何豌豆射手类植物，完成一个白天泳池关卡。"],
		[&"vanilla:roll_some_heads", "五颗星", "使用一颗坚果击倒5只僵尸。"],
		[&"vanilla:grounded", "空中管制", "不使用任何投手类植物，完成一个普通屋顶关卡。"],
		[&"vanilla:zombologist", "僵尸学家", "发现雪人僵尸。"],
		[&"vanilla:penny_pincher", "铁公鸡", "在一个关卡中连续拾取30枚硬币，不让任何一枚消失。"],
		[&"vanilla:sunny_days", "阳光满屋", "在一个关卡中获得8000阳光。"],
		[&"vanilla:popcorn_party", "爆米花派对", "在一个关卡中使用玉米加农炮消灭2只巨人僵尸。"],
		[&"vanilla:good_morning", "全日无休", "只种植蘑菇和咖啡豆，完成一个白天关卡。"],
		[&"vanilla:no_fungus_among_us", "无菇之夜", "不种植任何蘑菇，完成一个夜晚关卡。"],
		[&"vanilla:beyond_the_grave", "狂热死忠", "完成全部20个迷你游戏。"],
		[&"vanilla:immortal", "无懈可击", "在生存模式中坚持20波僵尸进攻。"],
		[&"vanilla:towering_wisdom", "天天向上", "将智慧树培育至100英尺高。"],
		[&"vanilla:mustache_mode", "大胡子模式", "开启胡须模式。"],
	]
	for index in entries.size():
		var entry: Array = entries[index]
		var achievement := Achievement.new()
		achievement.id = entry[0]
		achievement.title = entry[1]
		achievement.description = entry[2]
		var thumbnail := AtlasTexture.new()
		thumbnail.atlas = icons
		thumbnail.region = Rect2((index % 7) * 70, (index / 7) * 70, 70, 70)
		achievement.thumbnail = thumbnail
		achievement_manager.register_achievement(achievement)

func _create_audio_playback() -> void:
	main_music_playback = MainMusicPlayback.new()
	Global.audio_manager.bgm_changed.connect(main_music_playback._on_bgm_changed)
	Global.audio_manager.register_sfx("buttonclick", [load("res://vanilla/audio/sfx/buttonclick.ogg")])
	Global.audio_manager.register_sfx("seedlift", [load("res://vanilla/audio/sfx/seedlift.ogg")])
	Global.audio_manager.register_sfx("tap2", [load("res://vanilla/audio/sfx/tap2.ogg")])
	Global.audio_manager.register_sfx("diamond", [load("res://vanilla/audio/sfx/diamond.wav")])
	Global.audio_manager.register_sfx("prize", [load("res://vanilla/audio/sfx/prize.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("seed_drop", [load("res://vanilla/audio/sfx/tap2.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("lightfill", [load("res://vanilla/audio/sfx/lightfill.ogg")])
	Global.audio_manager.register_sfx("winmusic", [load("res://vanilla/audio/sfx/winmusic.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("gulp", [load("res://vanilla/audio/sfx/gulp.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("coffee", [load("res://vanilla/audio/sfx/coffee.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("wakeup", [load("res://vanilla/audio/sfx/wakeup.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("zombie_entering_water", [load("res://vanilla/audio/sfx/zombie_entering_water.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("zombie_splash", [load("res://vanilla/audio/sfx/zombiesplash.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("dolphin_before_jumping", [load("res://vanilla/audio/sfx/dolphin_before_jumping.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("dolphin_appears", [load("res://vanilla/audio/sfx/dolphin_appears.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("plastic_hit", [
		load("res://vanilla/audio/sfx/plastichit.ogg"),
		load("res://vanilla/audio/sfx/plastichit2.ogg"),
	], 5.0, 0.1)
	Global.audio_manager.register_sfx("shield_hit", [
		load("res://vanilla/audio/sfx/shieldhit.ogg"),
		load("res://vanilla/audio/sfx/shieldhit2.ogg"),
	], 10.0, 0.1)
	Global.audio_manager.register_sfx("points", [load("res://vanilla/audio/sfx/points.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("reverse_explosion", [load("res://vanilla/audio/sfx/reverse_explosion.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("cherrybomb", [load("res://vanilla/audio/sfx/cherrybomb.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("bowling", [load("res://vanilla/audio/sfx/bowling.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("bowlingimpact", [load("res://vanilla/audio/sfx/bowlingimpact.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("bowlingimpact2", [load("res://vanilla/audio/sfx/bowlingimpact2.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("juicy", [load("res://vanilla/audio/sfx/juicy.ogg")], 2.0, 0.1)
	Global.audio_manager.register_sfx("throw", [
		load("res://vanilla/audio/sfx/throw.ogg"),
		load("res://vanilla/audio/sfx/throw.ogg"),
		load("res://vanilla/audio/sfx/throw.ogg"),
		load("res://vanilla/audio/sfx/throw2.ogg"),
	], 10.0, 0.1)
	Global.audio_manager.register_sfx("spawn_sun", [load("res://vanilla/audio/sfx/throw.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx("snow_pea_sparkles", [load("res://vanilla/audio/sfx/snow_pea_sparkles.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx("dirt_rise", [load("res://vanilla/audio/sfx/dirt_rise.ogg")], 5.0, 0.1)
	Global.audio_manager.register_sfx("potato_mine", [load("res://vanilla/audio/sfx/potato_mine.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("bigchomp", [load("res://vanilla/audio/sfx/bigchomp.ogg")], -2.0, 0.1)
	Global.audio_manager.register_sfx("splat", [
		load("res://vanilla/audio/sfx/splat.ogg"),
		load("res://vanilla/audio/sfx/splat2.ogg"),
		load("res://vanilla/audio/sfx/splat3.ogg"),
	], 10.0, 0.1)
	Global.audio_manager.register_sfx("frozen", [load("res://vanilla/audio/sfx/frozen.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("jalapeno", [load("res://vanilla/audio/sfx/jalapeno.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("mindcontrolled", [load("res://vanilla/audio/sfx/mindcontrolled.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("plantern", [load("res://vanilla/audio/sfx/plantern.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("blover", [load("res://vanilla/audio/sfx/blover.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("yuck", [load("res://vanilla/audio/sfx/yuck.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("yuck2", [load("res://vanilla/audio/sfx/yuck2.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("plant", [
		load("res://vanilla/audio/sfx/plant.ogg"),
		load("res://vanilla/audio/sfx/plant2.ogg"),
	], 0.0, 0.1)
	Global.audio_manager.register_sfx("plant_water", [load("res://vanilla/audio/sfx/plant_water.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("pool_cleaner", [load("res://vanilla/audio/sfx/pool_cleaner.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("lawnmower", [load("res://vanilla/audio/sfx/lawnmower.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("shoop", [load("res://vanilla/audio/sfx/shoop.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("chomp", [
		load("res://vanilla/audio/sfx/chomp.ogg"),
		load("res://vanilla/audio/sfx/chomp2.ogg"),
	], 0.0, 0.1)
	Global.audio_manager.register_sfx("chompsoft", [load("res://vanilla/audio/sfx/chompsoft.ogg")], 4.0, 0.1)
	Global.audio_manager.register_sfx("umbrella", [load("res://vanilla/audio/sfx/throw2.ogg")], 2.0, 0.1)
	Global.audio_manager.register_sfx("grassstep", [load("res://vanilla/audio/sfx/grassstep.ogg")], 2.0, 0.1)
	Global.audio_manager.register_sfx("bungee_scream", [
		load("res://vanilla/audio/sfx/bungee_scream.ogg"),
		load("res://vanilla/audio/sfx/bungee_scream2.ogg"),
		load("res://vanilla/audio/sfx/bungee_scream3.ogg"),
	], 2.0, 0.1)
	Global.audio_manager.register_sfx("floop", [load("res://vanilla/audio/sfx/floop.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("boing", [load("res://vanilla/audio/sfx/boing.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("jack_surprise", [
		load("res://vanilla/audio/sfx/jack_surprise.ogg"),
		load("res://vanilla/audio/sfx/jack_surprise2.ogg"),
	], 0.0, 0.1)
	Global.audio_manager.register_sfx("jackinthebox", [load("res://vanilla/audio/sfx/jackinthebox.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("explosion", [load("res://vanilla/audio/sfx/explosion.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("balloon_pop", [load("res://vanilla/audio/sfx/balloon_pop.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("tire_pop", [load("res://vanilla/audio/sfx/balloon_pop.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("basketball", [load("res://vanilla/audio/sfx/basketball.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx("ballooninflate", [load("res://vanilla/audio/sfx/ballooninflate.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("digger_zombie", [load("res://vanilla/audio/sfx/digger_zombie.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("dirt_rise", [load("res://vanilla/audio/sfx/dirt_rise.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("gravestone_rumble", [load("res://vanilla/audio/sfx/gravestone_rumble.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("pogo_zombie", [load("res://vanilla/audio/sfx/pogo_zombie.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx("bonk", [load("res://vanilla/audio/sfx/bonk.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"rain", [load("res://vanilla/audio/sfx/rain.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"thunder", [
		load("res://vanilla/audio/sfx/thunder.ogg"),
	], 10.0, 0.1)
	Global.audio_manager.register_sfx("vase_breaking", [load("res://vanilla/audio/sfx/vase_breaking.ogg")], 0.0, 0.1)

	Global.audio_manager.register_sfx(&"bleep", [load("res://vanilla/audio/sfx/bleep.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"tap", [load("res://vanilla/audio/sfx/tap.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"gravebutton", [load("res://vanilla/audio/sfx/gravebutton.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"buzzer", [load("res://vanilla/audio/sfx/buzzer.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"pause", [load("res://vanilla/audio/sfx/pause.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"paper", [load("res://vanilla/audio/sfx/paper.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"roll_in", [load("res://vanilla/audio/sfx/roll_in.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"doomshroom", [load("res://vanilla/audio/sfx/doomshroom.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"bugspray", [load("res://vanilla/audio/sfx/bugspray.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"phonograph", [load("res://vanilla/audio/sfx/phonograph.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"ceramic", [load("res://vanilla/audio/sfx/ceramic.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"chime", [load("res://vanilla/audio/sfx/chime.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"fume", [load("res://vanilla/audio/sfx/fume.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"puff", [load("res://vanilla/audio/sfx/puff.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"gravebusterchomp", [load("res://vanilla/audio/sfx/gravebusterchomp.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"squash_hmm", [
		load("res://vanilla/audio/sfx/squash_hmm.ogg"),
		load("res://vanilla/audio/sfx/squash_hmm.ogg"),
		load("res://vanilla/audio/sfx/squash_hmm2.ogg"),
	], 2.0, 0.1)
	Global.audio_manager.register_sfx(&"kernel_splat", [
		load("res://vanilla/audio/sfx/kernelpult.ogg"),
		load("res://vanilla/audio/sfx/kernelpult2.ogg"),
	], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"butter", [load("res://vanilla/audio/sfx/butter.ogg")], 2.0, 0.1)
	Global.audio_manager.register_sfx(&"melon_impact", [
		load("res://vanilla/audio/sfx/melonimpact.ogg"),
		load("res://vanilla/audio/sfx/melonimpact2.ogg"),
	], -5.0, 0.1)
	Global.audio_manager.register_sfx(&"firepea", [load("res://vanilla/audio/sfx/firepea.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"ignite", [
		load("res://vanilla/audio/sfx/ignite.ogg"),
		load("res://vanilla/audio/sfx/ignite.ogg"),
		load("res://vanilla/audio/sfx/ignite.ogg"),
		load("res://vanilla/audio/sfx/ignite2.ogg"),
	], 5.0, 0.1)
	Global.audio_manager.register_sfx(&"polevault", [load("res://vanilla/audio/sfx/polevault.ogg")], 5.0, 0.1)
	Global.audio_manager.register_sfx(&"newspaper_rip", [load("res://vanilla/audio/sfx/newspaper_rip.ogg")], -2.0, 0.1)
	Global.audio_manager.register_sfx(&"newspaper_rarrgh", [
		load("res://vanilla/audio/sfx/newspaper_rarrgh.ogg"),
		load("res://vanilla/audio/sfx/newspaper_rarrgh2.ogg"),
		load("res://vanilla/audio/sfx/newspaper_rarrgh2.ogg"),
	], -2.0, 0.1)
	Global.audio_manager.register_sfx(&"dancer", [load("res://vanilla/audio/sfx/dancer.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"zamboni", [load("res://vanilla/audio/sfx/zamboni.ogg")], 5.0, 0.1)
	Global.audio_manager.register_sfx(&"ladder_zombie", [load("res://vanilla/audio/sfx/ladder_zombie.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"rvthrow", [load("res://vanilla/audio/sfx/RVthrow.ogg")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"hydraulic", [load("res://vanilla/audio/sfx/hydraulic.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"imp", [
		load("res://vanilla/audio/sfx/imp.ogg"),
		load("res://vanilla/audio/sfx/imp2.ogg"),
	], 5.0, 0.1)
	Global.audio_manager.register_sfx(&"jack_surprise", [
		load("res://vanilla/audio/sfx/jack_surprise.ogg"),
		load("res://vanilla/audio/sfx/jack_surprise.ogg"),
		load("res://vanilla/audio/sfx/jack_surprise2.ogg"),
	], 1.0, 0.1)
	Global.audio_manager.register_sfx(&"tapglass", [load("res://vanilla/audio/sfx/tapglass.wav")], 0.0, 0.0)
	Global.audio_manager.register_sfx(&"dave_short", [
		load("res://vanilla/audio/sfx/crazydaveshort1.ogg"),
		load("res://vanilla/audio/sfx/crazydaveshort2.ogg"),
		load("res://vanilla/audio/sfx/crazydaveshort3.ogg"),
	], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"dave_long", [
		load("res://vanilla/audio/sfx/crazydavelong1.ogg"),
		load("res://vanilla/audio/sfx/crazydavelong2.ogg"),
		load("res://vanilla/audio/sfx/crazydavelong3.ogg"),
	], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"dave_extralong", [
		load("res://vanilla/audio/sfx/crazydaveextralong1.ogg"),
		load("res://vanilla/audio/sfx/crazydaveextralong2.ogg"),
		load("res://vanilla/audio/sfx/crazydaveextralong3.ogg"),
	], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"dave_crazy", [load("res://vanilla/audio/sfx/crazydavecrazy.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"dave_scream", [load("res://vanilla/audio/sfx/crazydavescream.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"dave_scream2", [load("res://vanilla/audio/sfx/crazydavescream2.ogg")], 0.0, 0.1)

func _create_save_manager() -> void:
	save_manager = SaveManager.new()

func _create_player_manager() -> void:
	player_manager = PlayerManager.new()
	player_manager.load_last_profile()
	if not player_manager.needs_initial_name:
		player_manager.save_current_profile()

func _register_levels() -> void:
	level_manager = LevelManager.new()
	survival_manager = SurvivalManager.new()
	# 按菜单行注册普通、困难、无尽，每行按场景顺序排列。
	var survival_path := "res://vanilla/level/survival/levels"
	for suffix in ["", "_hard", "_endless"]:
		for terrain in ["day", "night", "pool", "fog", "roof"]:
			var id := "survival_%s%s" % [terrain, suffix]
			var path := survival_path.path_join(id).path_join(id + ".tres")
			_register_survival_level(load(path) as SurvivalLevelDefinition)
	adventure_manager = AdventureManager.new()
	# 按小关目录加载独立定义；身份和显示编号由资源声明，不假定每区十关。
	var levels_path := "res://vanilla/level/adventure/levels"
	var folders := DirAccess.get_directories_at(levels_path)
	folders.sort()
	for folder in folders:
		var folder_path := levels_path.path_join(folder)
		for file in ResourceLoader.list_directory(folder_path):
			if not file.ends_with(".tres"):
				continue
			var definition := load(folder_path.path_join(file)) as AdventureLevelDefinition
			if adventure_manager.register_definition(definition):
				level_manager.register_level(definition)
	level_manager.register_level(load("res://vanilla/level/classic_level/test_level.tres") as LevelDefinition)





# 每个生存关使用独立存档槽，重新进入时先询问是否继续。
func _register_survival_level(definition: SurvivalLevelDefinition) -> void:
	if not survival_manager.register_definition(definition):
		return
	level_manager.register_level(definition)


# 调试播放MV前退出当前关卡，清理规则、输入和关卡UI。
func _credits_command(positional: Array, options: Dictionary) -> Variant:
	if not positional.is_empty() or not options.is_empty():
		return {"error": "用法：credits"}
	if not Global.scene_manager.scene_dict.has(&"credits"):
		return {"error": "胜利MV场景未注册"}
	if level != null:
		level.quit()
		level = null
	Global.unpause()
	if not Global.scene_manager.change_scene(&"credits"):
		return {"error": "无法进入胜利MV场景"}
	return "正在播放胜利MV"


# 控制台进入花园同样遵守关卡退出契约。
func _garden_command(positional: Array, options: Dictionary) -> Variant:
	if not options.is_empty():
		return {"error": "用法：garden | garden add <plant_id>"}
	if positional.size() == 2 and str(positional[0]) == "add":
		return _garden_add_plant(StringName(str(positional[1])))
	if not positional.is_empty():
		return {"error": "用法：garden | garden add <plant_id>"}
	if level != null:
		level.quit()
		level = null
	Global.unpause()
	return "已进入温室" if Global.scene_manager.change_scene(&"vanilla:greenhouse") else {"error": "温室场景未注册"}


func _garden_add_plant(plant_id: StringName) -> Variant:
	var definition := Global.entity_registry.get_definition(plant_id)
	if definition == null or definition.category != &"plant":
		return {"error": "未注册的植物类型：%s" % plant_id}
	var profile := player_manager.current_profile
	if profile == null:
		return {"error": "当前没有玩家档案"}
	var free_slots := GreenHouse.free_slots(profile)
	if free_slots.is_empty():
		return {"error": "温室已满，没有空槽位"}
	var plant := Global.entity_registry.create(plant_id, &"garden") as Plant
	if plant == null:
		return {"error": "无法创建植物：%s" % plant_id}
	if Component.get_comp(plant, GardenComponent) == null:
		plant.free()
		return {"error": "植物 %s 未接入花园情境" % plant_id}
	var record := profile.zen_garden.create_plant(plant_id, &"vanilla:greenhouse", free_slots[0])
	var error := player_manager.save_current_profile()
	if error != OK:
		profile.zen_garden.remove_plant(record.id)
		plant.free()
		return {"error": "保存盆栽失败：%s" % error_string(error)}
	var view := zen_garden.scene
	if is_instance_valid(view) and view.scene_id == record.scene_id:
		view.show_plant(record, plant)
	else:
		plant.free()
	return "已向温室添加 %s 幼苗（槽位 %s）" % [plant_id, record.slot_id]


func _complete_garden_command(context: Dictionary) -> Array[String]:
	if not context.active_option.is_empty():
		return []
	if context.positional_index == 0:
		return ["add"]
	var tokens: Array = context.tokens
	if context.positional_index != 1 or tokens.size() < 2 or str(tokens[1]) != "add":
		return []
	var result: Array[String] = []
	for plant_id in Global.entity_registry.get_entities_in_category(&"plant"):
		result.append(str(plant_id))
	return result


func _complete_level_command(context: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if context.positional_index != 0 or not context.active_option.is_empty():
		return result
	for level_id in level_manager.get_level_ids():
		result.append(str(level_id))
	return result


func _level_command(positional: Array, options: Dictionary) -> Variant:
	if positional.size() != 1 or not options.is_empty():
		return {"error": "用法：level <level_id>"}
	var level_id := StringName(str(positional[0]))
	if not level_manager.has_level(level_id):
		return {"error": "未知关卡：%s" % level_id}

	# 调试跳关同样走关卡退出契约，防止旧关卡的进程、输入和 UI 留到新场景。
	if level != null:
		level_manager.exit_current_level()
	Global.unpause()
	if not level_manager.enter_level(level_id):
		return {"error": "无法进入关卡：%s" % level_id}
	return "正在进入关卡：%s" % level_id



#region 实体装配辅助方法

func _register_plant(
	registry: EntityRegistry,
	entity_id: StringName,
	path: String,
	tags: Dictionary = {},
	slot: StringName = &"main",
	aquatic: bool = false,
) -> void:
	registry.register_entity(entity_id, load(path) as PackedScene, &"plant", tags, &"vanilla")
	if aquatic:
		registry.register_tag(entity_id, &"aquatic", &"vanilla", &"classic")
	registry.register_modifier(entity_id, &"classic", &"vanilla:grid_occupancy", func(plant: Plant) -> void:
		var occupancy := GridOccupancyComponent.new()
		occupancy.footprint[0].slot = slot
		plant.add_child(occupancy)
	, -100)
	registry.register_modifier(entity_id, &"garden", &"vanilla:garden", func(plant: Plant) -> void:
		Component.remove_all_components(plant)
		var garden_comp := GardenComponent.new()
		garden_comp.aquatic = aquatic
		plant.add_child(garden_comp)
	)

static func _add_standard_plant_components(
	plant: Plant,
	collision_height := 0.375,
	health_component_type: Variant = PlantHealthComponent,
	max_health: int = 300,
) -> void:
	plant.add_child(Position3DComponent.new())
	var geometry_comp := BoxGeometryComponent.new()
	geometry_comp.initialize({
		# 原版普通 GetPlantRect 为 Rect(mX + 10, mY, 60, 80)。
		"offset_3d": Vector3(0.0, 0.0, collision_height),
		"half_extents": Vector3(60.0 / 160.0, 0.15, collision_height),
	})
	plant.add_child(geometry_comp)
	var health_comp := health_component_type.new() as HealthComponent
	assert(health_comp != null, "植物生命组件必须继承 HealthComponent。")
	health_comp.initialize({"max_health": max_health})
	plant.add_child(health_comp)

static func _add_blink(plant: Plant, config: Dictionary) -> void:
	var blink_comp := BlinkComponent.new()
	blink_comp.initialize(config)
	plant.add_child(blink_comp)

static func _standard_blink_config(blocked_active_paths: Array[StringName] = []) -> Dictionary:
	return {
		"interval_range": Vector2(4.0, 8.0),
		"initial_interval_range": Vector2(4.0, 8.0),
		"blocked_active_paths": blocked_active_paths,
		"variants": [_blink_variant("parameters/Blink")],
	}

static func _blink_variant(animation_path: String, weight := 1.0) -> Dictionary:
	return {
		"request_path": StringName(animation_path + "OneShot/request"),
		"active_path": StringName(animation_path + "OneShot/active"),
		"seek_path": StringName(animation_path + "TimeSeek/seek_request"),
		"position_path": StringName(animation_path + "/current_position"),
		"weight": weight,
	}


static func _add_plain_zombie_components(zombie: Zombie, health_comp: HealthComponent = null, movement_data: Dictionary = {}) -> void:
	var visual := zombie as NormalZombieBase
	visual.set_mustache_enabled(Global.game.mustache_enabled)
	Global.game.mustache_changed.connect(visual.set_mustache_enabled)
	zombie.add_child(ZombieStatusComponent.new())
	var attack_comp := NormalZombieAttackComponent.new()
	attack_comp.initialize({})
	zombie.add_child(attack_comp)
	var movement_comp := NormalZombieMovementComponent.new()
	movement_comp.initialize(movement_data)
	zombie.add_child(movement_comp)
	zombie.add_child(Position3DComponent.new())
	if health_comp == null:
		health_comp = NormalZombieHealthComponent.new()
	if health_comp is FlagZombieHealthComponent:
		zombie.add_child(FlagZombieDropComponent.new())
	elif zombie is ScreenDoorZombie:
		zombie.add_child(ScreenDoorZombieDropComponent.new())
	else:
		zombie.add_child(NormalZombieDropComponent.new())
	health_comp.initialize({"max_health": 270})
	zombie.add_child(health_comp)
	var geometry_comp := BoxGeometryComponent.new()
	geometry_comp.initialize({"offset_3d": Vector3(-0.1, 0, 110.0 / 160.0), "half_extents": Vector3(0.2625, 0.15, 110.0 / 160.0)})
	zombie.add_child(geometry_comp)


static func _add_dancer_components(zombie: Zombie, health_value: int, rises: bool, formation_comp: DancerFormationComponent) -> void:
	formation_comp.initialize({})
	zombie.add_child(formation_comp)
	zombie.add_child(ZombieStatusComponent.new())
	var attack_comp := DancerAttackComponent.new()
	attack_comp.initialize({})
	zombie.add_child(attack_comp)
	var movement_comp := DancerMovementComponent.new()
	movement_comp.initialize({})
	zombie.add_child(movement_comp)
	zombie.add_child(Position3DComponent.new())
	var drop_comp := DancerDropComponent.new()
	drop_comp.initialize({
		"arm_drop_id": StringName("%s_arm" % zombie.entity_id),
		"head_drop_id": StringName("%s_head" % zombie.entity_id),
	})
	zombie.add_child(drop_comp)
	var health_comp := DancerHealthComponent.new()
	health_comp.initialize({
		"max_health": health_value,
	})
	zombie.add_child(health_comp)
	var geometry_comp := BoxGeometryComponent.new()
	geometry_comp.initialize({
		"offset_3d": Vector3(-8.0 / 80.0, 0.0, 115.0 / 160.0),
		"half_extents": Vector3(42.0 / 160.0, 0.15, 115.0 / 160.0),
	})
	zombie.add_child(geometry_comp)
	if rises:
		var rising_comp := GraveRisingComponent.new()
		# 伴舞已有 DancerRise.xml 对应粒子，避免再生成墓碑出土手臂。
		rising_comp.initialize({
			"duration": 1.5,
			"depth": 200.0 / 80.0,
			"rise_portion": 1.0,
			"rise_effect_id": &"",
		})
		zombie.add_child(rising_comp)


#endregion

#region 商店注册辅助方法

# 回调只读取档案；查询或刷新界面时不会发放奖励。
static func _after_level(level: int) -> Callable:
	return func(profile: PlayerProfile) -> bool:
		return profile.finished_adventure_count > 0 or profile.adventure_level >= level

#endregion

#region 卡片装配辅助方法

## 配置工厂刚创建的卡片；bind 参数固定，避免循环闭包引用可变数据。
static func _configure_card(card: Card, entity_id: StringName, base_cost: int, cooldown: float,
		initial_cooldown: float = 0.0) -> void:
	card.card_entity = entity_id
	card.base_cost = base_cost
	card.cool_down = cooldown
	card.initial_cool_down = initial_cooldown

static func _configure_bowling_card(card: Card, entity_scenario: StringName) -> void:
	card.card_entity = &"wallnut"
	card.entity_scenario = entity_scenario
	card.costs_sun = false
	card.cool_down = 0.0
	if entity_scenario == &"explode_o_nut":
		card.preview_scene = preload("res://vanilla/entities/plants/wallnut/explode_o_nut_preview.tscn")

#endregion

#region 实体创建时的原版配置

static func _initialize_entity(entity: Entity) -> void:
	# 阵营是实体类别的基础身份，必须在工厂出口统一建立。若依赖刷怪器等
	# 某个调用方补写，调试命令、召唤物和 Mod 入口会把僵尸保留为枚举默认的植物阵营。
	if entity is Character:
		match entity.category:
			&"plant": (entity as Character).faction = Character.Faction.Plant
			&"zombie": (entity as Character).faction = Character.Faction.Zombie
	# 新建与读档重建共用此入口，阴影层级不依赖坐标组件每帧修正。
	var shadow := (entity as Character).shadow if entity is Character else entity.find_child("Shadow") as Node2D
	if shadow != null:
		# 僵尸容器高于植物容器，阴影需额外下压到同排植物之下。
		var shadow_layer := -4 if entity.category == &"zombie" else -1
		var body_layer := (entity as Character).body.z_index if entity is Character else 0
		shadow.z_index = mini(shadow_layer, body_layer - 1)

static func _configure_entity_position_visual(entity: Entity) -> void:
	var position_comp := Component.get_comp(entity, Position3DComponent) as Position3DComponent
	if position_comp == null:
		return
	if entity.category in [&"plant", &"zombie", &"projectile", &"debris"]:
		position_comp.sync_depth_sort = true
	position_comp.shadow = (entity as Character).shadow if entity is Character else entity.find_child("Shadow") as Node2D

#endregion


## 只返回指定场地所属的当前战斗，独立场景和已退出的场地返回空。
func get_battle_for(board: Board) -> LawnBattleLevel:
	var current := battle
	return current if board != null and current != null and current.board == board else null


func is_battle_running(board: Board) -> bool:
	var current := get_battle_for(board)
	return current != null and current.lifecycle == Level.Lifecycle.Active and current.phase == LawnBattleLevel.Phase.Playing and not Global.get_tree().paused
