class_name Vanilla extends Mod

#region Mod 生命周期

func activate() -> void:
	_register_settings()
	_register_ui()
	_register_scenes()
	_register_audio()

	Global.game = GameManager.new()
	Global.game.initialize()
	Global.command_manager.register_command(
		&"vanilla", &"money", _money_command,
		"设置当前玩家持有的金钱", "money <money_num>",
	)
	Global.command_manager.register_command(
		&"vanilla", &"unlock", _unlock_command,
		"完全解锁单项权益；all 同时标记冒险一周目完成，不增加库存", "unlock <条目ID|all>", _complete_unlock_command,
	)


func _unlock_command(positional: Array, options: Dictionary) -> Variant:
	if positional.size() != 1 or not options.is_empty():
		return {"error": "用法：unlock <条目ID|all>，例如 unlock packet_upgrade"}
	var id := StringName(str(positional[0]).strip_edges())
	var catalog := Global.game.unlock_manager
	if id != &"all" and catalog.get_item(id) == null:
		return {"error": "未注册的解锁条目：%s。" % id}
	var ids: Array[StringName] = []
	if id == &"all":
		ids = catalog.get_item_ids()
	else:
		ids.append(id)
	var manager := Global.game.player_manager
	var profile := manager.current_profile
	var rollback := catalog.apply_unlock_items(profile, ids)
	var previous_finished := profile.finished_adventure_count
	if id == &"all":
		profile.finished_adventure_count = maxi(profile.finished_adventure_count, 1)
		profile.unlocks[&"adventure_completed"] = true
	var error := manager.save_current_profile()
	if error != OK:
		rollback.call()
		profile.finished_adventure_count = previous_finished
		return {"error": "解锁保存失败：" + error_string(error)}
	manager.profile_changed.emit()
	return "已完全解锁目录中的 %d 项权益，并标记冒险一周目完成。" % ids.size() if id == &"all" else "已完全解锁：%s。" % id


func _complete_unlock_command(context: Dictionary) -> Array[String]:
	var candidates: Array[String] = []
	if context.positional_index == 0:
		candidates.append("all")
		for id in Global.game.unlock_manager.get_item_ids():
			candidates.append(str(id))
	return candidates


func _money_command(positional: Array, options: Dictionary) -> Variant:
	if positional.size() != 1 or not options.is_empty():
		return {"error": "用法：money <money_num>，money_num 必须是 0～999990 的整数"}
	var value := str(positional[0])
	if not value.is_valid_int() or value.to_int() < 0 or value.to_int() > 999990:
		return {"error": "money_num 必须是 0～999990 的整数"}
	var manager := Global.game.player_manager
	var previous := manager.current_profile.coins
	manager.current_profile.coins = value.to_int()
	var error := manager.save_current_profile()
	if error != OK:
		manager.current_profile.coins = previous
		return {"error": "金钱保存失败：%s" % error_string(error)}
	var coin_bank := Global.ui_manager.get_panel(&"coin_bank") as CoinBank
	if coin_bank:
		coin_bank.show_amount(manager.current_profile.coins)
	return "当前金钱已设为 %d" % manager.current_profile.coins

#endregion

#region 设置注册

func _register_settings() -> void:
	Global.settings.register_setting(
		_bool_setting(&"vanilla:gameplay/auto_collect_sun", BaseSetting.Category.Gameplay, "自动收集阳光", true),
	)
	Global.settings.register_setting(_float_setting(&"vanilla:audio/master_volume", BaseSetting.Category.Audio, "主音量", 1.0, 0, _apply_audio_bus.bind("Master")))
	Global.settings.register_setting(_float_setting(&"vanilla:audio/music_volume", BaseSetting.Category.Audio, "音乐音量", 0.5, 10, _apply_audio_bus.bind("BGM")))
	Global.settings.register_setting(_float_setting(&"vanilla:audio/sfx_volume", BaseSetting.Category.Audio, "音效音量", 0.5, 20, _apply_audio_bus.bind("SFX")))
	Global.settings.register_setting(_bool_setting(&"vanilla:video/fullscreen", BaseSetting.Category.Video, "全屏", false, _apply_fullscreen))
	var number_keys: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
	for index in number_keys.size():
		Global.settings.register_setting(
			_input_setting(
				StringName("vanilla:select_card_%d" % (index + 1)),
				"选择/取消第 %d 个卡槽" % (index + 1),
				number_keys[index],
				index
			)
		)
	Global.settings.register_setting(
		_input_setting(&"vanilla:toggle_shovel", "拿起/放回铲子", KEY_S, 20),
	)
	Global.settings.register_setting(
		_input_setting(&"vanilla:toggle_gizmos", "显示/隐藏调试线框", KEY_G, 21),
	)
	# 直接绑定插件使用的输入动作，使改键、冲突检测和恢复默认值共用设置系统。
	Global.settings.register_setting(
		_input_setting(&"limbo_console_toggle", "打开/关闭控制台", KEY_QUOTELEFT, 22),
	)

#endregion

#region 设置定义辅助

func _float_setting(
		id: StringName,
		category: BaseSetting.Category,
		label: String,
		default_value: float,
		order: int,
		apply_callback: Callable = Callable(),
) -> FloatSetting:
	var definition := FloatSetting.new()
	definition.id = id
	definition.provider = &"vanilla"
	definition.category = category
	definition.label = label
	definition.default_value = default_value
	definition.minimum = 0.0
	definition.maximum = 1.0
	definition.step = 0.01
	definition.order = order
	definition.apply_callback = apply_callback
	return definition


func _bool_setting(
		id: StringName,
		category: BaseSetting.Category,
		label: String,
		default_value: bool = false,
		apply_callback: Callable = Callable(),
) -> BoolSetting:
	var definition := BoolSetting.new()
	definition.id = id
	definition.provider = &"vanilla"
	definition.category = category
	definition.label = label
	definition.default_value = default_value
	definition.apply_callback = apply_callback
	return definition


func _input_setting(id: StringName, label: String, keycode: Key, order: int) -> InputSetting:
	var definition := InputSetting.new()
	definition.id = id
	definition.provider = &"vanilla"
	definition.category = BaseSetting.Category.Control
	definition.label = label
	definition.order = order
	var event := InputEventKey.new()
	# 使用物理键位，使默认快捷键不随用户键盘布局变化。
	event.physical_keycode = keycode
	definition.default_events = [event]
	definition.apply_callback = _apply_input_binding.bind(id)
	definition.unregister_callback = _unregister_input_binding.bind(id)
	return definition

#endregion

#region 设置应用回调

func _apply_audio_bus(value: float, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(value))
		AudioServer.set_bus_mute(bus, is_zero_approx(value))


func _apply_fullscreen(enabled: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _apply_input_binding(encoded_events: Array, action_id: StringName) -> void:
	if not InputMap.has_action(action_id):
		InputMap.add_action(action_id)
	InputMap.action_erase_events(action_id)
	for event: InputEvent in InputSetting.decode_events(encoded_events):
		InputMap.action_add_event(action_id, event)


func _unregister_input_binding(action_id: StringName) -> void:
	InputMap.erase_action(action_id)

#endregion

#region UI、场景与音频注册

func _register_ui() -> void:
	Global.ui_manager.register_panel("options_menu", load("res://vanilla/global/ui/options_menu/options_menu.tscn"))
	Global.ui_manager.register_panel("select_player_menu", load("res://vanilla/global/ui/select_player_menu/select_player_menu.tscn"))
	Global.ui_manager.register_panel("rename_player_panel", load("res://vanilla/global/ui/rename_player_panel/rename_player_panel.tscn"))
	Global.ui_manager.register_panel("garden_switch", load("res://vanilla/global/ui/garden_switch/garden_switch.tscn"))
	Global.ui_manager.register_panel("zen_garden_shop_button", load("res://vanilla/global/ui/zen_garden_shop_button/zen_garden_shop_button.tscn"))
	Global.ui_manager.register_panel("settings_panel", load("res://vanilla/global/ui/settings_panel/settings_panel.tscn"))

	Global.ui_manager.register_panel("seed_bank", load("res://vanilla/global/ui/seed_bank/seed_bank.tscn"))
	Global.ui_manager.register_panel("shovel_bank", load("res://vanilla/global/ui/shovel_bank/shovel_bank.tscn"))
	#region 花园工具架
	Global.ui_manager.register_panel("wheel_barrow_bank", load("res://vanilla/global/ui/wheel_barrow_bank/wheel_barrow_bank.tscn"))
	Global.ui_manager.register_panel("glove_bank", load("res://vanilla/global/ui/glove_bank/glove_bank.tscn"))
	Global.ui_manager.register_panel("money_sign_bank", load("res://vanilla/global/ui/money_sign_bank/money_sign_bank.tscn"))
	Global.ui_manager.register_panel("treefood_bank", load("res://vanilla/global/ui/treefood_bank/treefood_bank.tscn"))
	Global.ui_manager.register_panel("fertilizer_bank", load("res://vanilla/global/ui/fertilizer_bank/fertilizer_bank.tscn"))
	Global.ui_manager.register_panel("watering_can_bank", load("res://vanilla/global/ui/watering_can_bank/watering_can_bank.tscn"))
	Global.ui_manager.register_panel("bug_spray_bank", load("res://vanilla/global/ui/bug_spray_bank/bug_spray_bank.tscn"))
	Global.ui_manager.register_panel("chocolate_bank", load("res://vanilla/global/ui/chocolate_bank/chocolate_bank.tscn"))
	Global.ui_manager.register_panel("phonograph_bank", load("res://vanilla/global/ui/phonograph_bank/phonograph_bank.tscn"))
	#endregion
	Global.ui_manager.register_panel("hammer_cursor", load("res://vanilla/global/ui/hammer_cursor/hammer_cursor.tscn"))
	Global.ui_manager.register_panel("coin_bank", load("res://vanilla/global/ui/coin_bank/coin_bank.tscn"))

	Global.ui_manager.register_panel("seed_chooser", load("res://vanilla/global/ui/seed_chooser/seed_chooser.tscn"))

	Global.ui_manager.register_panel("game_menu_button", load("res://vanilla/global/ui/game_menu_button/game_menu_button.tscn"))

	Global.ui_manager.register_panel("options_menu_in_game", load("res://vanilla/global/ui/options_menu_in_game/options_menu_in_game.tscn"))

	Global.ui_manager.register_panel("game_rewind", load("res://vanilla/global/ui/game_rewind/game_rewind.tscn"))

	Global.ui_manager.register_panel("progress_meter", load("res://vanilla/global/ui/progress_meter/progress_meter.tscn"))
	Global.ui_manager.register_panel("level_title", load("res://vanilla/global/ui/level_title/level_title.tscn"))
	Global.ui_manager.register_panel("conveyor_belt", load("res://vanilla/global/ui/conveyor_belt/conveyor_belt.tscn"))

	Global.ui_manager.register_panel("dialog", load("res://vanilla/global/ui/dialog/dialog.tscn"))
	Global.ui_manager.register_panel("almanac", load("res://vanilla/global/ui/almanac/almanac.tscn"))
	Global.ui_manager.register_panel("tutorial_message", load("res://vanilla/global/ui/tutorial_message/tutorial_message.tscn"))
	Global.ui_manager.register_panel("location_title", load("res://vanilla/global/ui/location_title/location_title.tscn"))
	Global.ui_manager.register_panel("screen_fade", load("res://vanilla/global/ui/screen_fade/screen_fade.tscn"))
func _register_scenes() -> void:
	Global.scene_manager.register_scene("adventure_intro", load("res://vanilla/scenes/adventure_intro_scene/adventure_intro_scene.tscn"))
	Global.scene_manager.register_scene("vanilla:tree_of_wisdom", load("res://vanilla/scenes/tree_of_wisdom_scene/tree_of_wisdom_scene.tscn"))
	Global.scene_manager.register_scene("start_menu", load("res://vanilla/scenes/start_menu/start_menu.tscn"))
	Global.scene_manager.register_scene("survival_menu", load("res://vanilla/scenes/survival_menu/survival_menu.tscn"))
	Global.scene_manager.register_scene("credits", load("res://vanilla/scenes/credits/credits.tscn"))
	Global.scene_manager.register_scene("credits_note", load("res://vanilla/scenes/credits_note_scene/credits_note_scene.tscn"))
	Global.scene_manager.register_scene("store", load("res://vanilla/scenes/store/store.tscn"))
	Global.scene_manager.register_scene("help", load("res://vanilla/scenes/help_scene/help_scene.tscn"))
	Global.scene_manager.register_scene("vanilla:greenhouse", load("res://vanilla/scenes/greenhouse/greenhouse.tscn"))
	Global.scene_manager.register_scene("vanilla:mushroom_garden", load("res://vanilla/scenes/mushroom_garden/mushroom_garden.tscn"))
	Global.scene_manager.register_scene("vanilla:aquarium", load("res://vanilla/scenes/aquarium/aquarium.tscn"))

	Global.scene_manager.register_scene("frontyard_day", load("res://vanilla/scenes/boards/frontyard_day/frontyard_day.tscn"))
	Global.scene_manager.register_scene("frontyard_night", load("res://vanilla/scenes/boards/frontyard_night/frontyard_night.tscn"))
	Global.scene_manager.register_scene("backyard_day", load("res://vanilla/scenes/boards/backyard_day/backyard_day.tscn"))
	Global.scene_manager.register_scene("backyard_night", load("res://vanilla/scenes/boards/backyard_night/backyard_night.tscn"))
	Global.scene_manager.register_scene("roof_day", load("res://vanilla/scenes/boards/roof_day/roof_day.tscn"))
	Global.scene_manager.register_scene("adventure_reward", load("res://vanilla/scenes/adventure_reward/regular_reward/regular_reward.tscn"))
	Global.scene_manager.register_scene("zombie_note_reward", load("res://vanilla/scenes/adventure_reward/zombie_note_reward/zombie_note_reward.tscn"))


	Global.scene_manager.register_scene("roof_night", load("res://vanilla/scenes/boards/roof_night/roof_night.tscn"))

func _register_audio() -> void:
	Global.audio_manager.register_sfx(&"evillaugh", [preload("res://vanilla/audio/sfx/evillaugh.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"dirt_rise", [preload("res://vanilla/audio/sfx/dirt_rise.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"limbs_pop", [preload("res://vanilla/audio/sfx/limbs_pop.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"boss_hydraulic", [load("res://vanilla/audio/sfx/hydraulic_short.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"boss_dave_scream", [load("res://vanilla/audio/sfx/bungee_scream.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"boss_boulder", [load("res://vanilla/audio/sfx/bossboulderattack.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"boss_explosion", [load("res://vanilla/audio/sfx/bossexplosion.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"watering", [load("res://vanilla/audio/sfx/watering.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"fertilizer", [load("res://vanilla/audio/sfx/fertilizer.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"loadingbar_flower", [load("res://vanilla/audio/sfx/loadingbar_flower.ogg")])
	Global.audio_manager.register_sfx(&"plantgrow", [load("res://vanilla/audio/sfx/plantgrow.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"hatchback_open", [load("res://vanilla/audio/sfx/hatchback_open.ogg")])
	Global.audio_manager.register_sfx(&"hatchback_close", [load("res://vanilla/audio/sfx/hatchback_close.ogg")])
	Global.audio_manager.register_sfx(&"losemusic", [load("res://vanilla/audio/sfx/losemusic.ogg")])
	Global.audio_manager.register_sfx(&"scream", [load("res://vanilla/audio/sfx/scream.ogg")], 0.0, 0.1)
	Global.audio_manager.register_bgm(&"mainmusic", load("res://vanilla/audio/mainmusic.it"))
	Global.audio_manager.register_sfx(&"shovel_pickup", [load("res://vanilla/audio/sfx/shovel.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"shovel_use", [load("res://vanilla/audio/sfx/plant2.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"coin_collect", [preload("res://vanilla/audio/sfx/coin.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"sun_collect", [preload("res://vanilla/audio/sfx/points.ogg")], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"money_falls", [load("res://vanilla/audio/sfx/moneyfalls.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"magnet_shroom", [load("res://vanilla/audio/sfx/magnetshroom.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"cob_launch", [load("res://vanilla/audio/sfx/coblaunch.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"cob_charge", [load("res://vanilla/audio/sfx/shoop.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"gargantuar_thump", [load("res://vanilla/audio/sfx/gargantuar_thump.ogg")], 2.0, 0.1)
	Global.audio_manager.register_sfx(&"zombie_falling", [
		preload("res://vanilla/audio/sfx/zombie_falling_1.ogg"),
		preload("res://vanilla/audio/sfx/zombie_falling_2.ogg"),
	], 10.0, 0.1)
	Global.audio_manager.register_sfx(&"gargantuar_death", [load("res://vanilla/audio/sfx/gargantudeath.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"gargantuar_swing", [load("res://vanilla/audio/sfx/swing.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"hammer_swing", [load("res://vanilla/audio/sfx/swing.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"rake_swing", [load("res://vanilla/audio/sfx/swing.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"low_groan", [
		preload("res://vanilla/audio/sfx/lowgroan.ogg"),
		preload("res://vanilla/audio/sfx/lowgroan2.ogg"),
	], 2.0, 0.1)
	var groans: Array[AudioStream] = [
		preload("res://vanilla/audio/sfx/groan.ogg"),
		preload("res://vanilla/audio/sfx/groan2.ogg"),
		preload("res://vanilla/audio/sfx/groan3.ogg"),
		preload("res://vanilla/audio/sfx/groan4.ogg"),
		preload("res://vanilla/audio/sfx/groan5.ogg"),
		preload("res://vanilla/audio/sfx/groan6.ogg"),
	]
	Global.audio_manager.register_sfx(&"groan", groans, 0.0, 0.1)
	Global.audio_manager.register_sfx(&"limbs_pop", [preload("res://vanilla/audio/sfx/limbs_pop.ogg")], 10.0, 0.1)
	var brains := groans.duplicate()
	brains.append_array([
		preload("res://vanilla/audio/sfx/sukhbir4.ogg"),
		preload("res://vanilla/audio/sfx/sukhbir5.ogg"),
		preload("res://vanilla/audio/sfx/sukhbir6.ogg"),
	])
	Global.audio_manager.register_sfx(&"brains", brains, 0.0, 0.1)
	var sod_roll_sound := preload("res://vanilla/audio/sfx/digger_zombie.ogg").duplicate() as AudioStreamOggVorbis
	sod_roll_sound.loop = true
	Global.audio_manager.register_sfx(&"sod_roll", [sod_roll_sound], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"ready_set_plant", [preload("res://vanilla/audio/sfx/readysetplant.ogg")])
	Global.audio_manager.register_sfx(&"huge_wave", [preload("res://vanilla/audio/sfx/hugewave.ogg")])
	Global.audio_manager.register_sfx(&"final_wave", [preload("res://vanilla/audio/sfx/finalwave.ogg")])
	Global.audio_manager.register_sfx(&"awooga", [preload("res://vanilla/audio/sfx/awooga.ogg")])
	Global.audio_manager.register_sfx(&"siren", [preload("res://vanilla/audio/sfx/siren.ogg")])
	Global.audio_manager.register_sfx(&"winmusic", [preload("res://vanilla/audio/sfx/winmusic.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"final_fanfare", [preload("res://vanilla/audio/sfx/finalfanfare.ogg")], 0.0, 0.1)
	Global.audio_manager.register_sfx(&"lightfill", [preload("res://vanilla/audio/sfx/lightfill.ogg")])
	Global.audio_manager.register_sfx(&"imp", [load("res://vanilla/audio/sfx/imp.ogg")], 0.0, 0.1)

#endregion
