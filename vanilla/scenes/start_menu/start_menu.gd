class_name StartMenu extends Control
## 游戏的主菜单

@export var animation_player: AnimationPlayer
@export var adventure_button: AdventureMenuButton
@export var start_adventure_button: BaseButton
@export var hand: Node2D
@export var hand_animation_player: AnimationPlayer
@export var achievement_scene: AchievementScene

enum Phase {
	Opening,
	Ready,
	Starting,
	SwitchingAchievements,
	ViewingAchievements,
}

var _phase := Phase.Opening
var _adventure_definition: AdventureLevelDefinition
var _achievement_tween: Tween
var _garden_need_refresh_left := 0.0

## 随档案进度显示的入口
@export var almanac_button: BaseButton
@export var store_button: BaseButton
@export var garden_button: BaseButton
@export var garden_water_bubble: Control
@export var minigames_button: BaseButton
@export var puzzle_button: BaseButton
@export var survival_button: BaseButton
@export var trophy: SunflowerTrophy

## 玩家档案标签
@export var username_label: Label

func _ready():
	_set_buttons_disabled(true)
	animation_player.play("start_menu_load")
	if Global.game == null or Global.game.player_manager == null:
		await Global.mod_manager.all_mods_activated
	if Global.game == null or Global.game.player_manager == null:
		return
	Global.audio_manager.play_sfx(&"roll_in")
	_bind_button_audio()
	Global.audio_manager.play_bgm(&"mainmusic")
	Global.game.main_music_playback.select_bgm(&"crazy_dave")
	Global.game.player_manager.profile_changed.connect(_refresh_profile)
	_refresh_profile()
	if animation_player.is_playing():
		await animation_player.animation_finished
	_phase = Phase.Ready
	if Global.game.player_manager.needs_initial_name:
		_open_initial_name_dialog()
	else:
		_set_buttons_disabled(false)

## 首次启动先完成命名，确认前保留主菜单的输入锁定。
func _open_initial_name_dialog() -> void:
	var editor := Global.ui_manager.open_panel(&"rename_player_panel", {
		"title": "新建用户", "name": "", "required": true,
	}) as RenamePlayerPanel
	editor.submitted.connect(_submit_initial_name.bind(editor))

func _submit_initial_name(value: String, editor: RenamePlayerPanel) -> void:
	var players := Global.game.player_manager
	var message := players.validate_name(value)
	if message.is_empty():
		var error := players.create_profile(value)
		if error == OK:
			Global.ui_manager.close_panel_instance(editor)
			_set_buttons_disabled(false)
			return
		message = "保存用户失败：%s" % error_string(error)
	else:
		message = "请输入你的名字，以便保存游戏记录和游戏进度。"
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": "请输入你的名字：", "content": message,
		"button_count": 1, "button_text": "确定",
	}) as Dialog
	dialog.layer = editor.layer + 1
	dialog.single_button_pressed.connect(func() -> void:
		Global.ui_manager.close_panel_instance(dialog)
		editor.focus_input())

func _process(delta: float) -> void:
	if Global.game == null or Global.game.player_manager == null:
		return
	_garden_need_refresh_left -= delta
	if _garden_need_refresh_left <= 0.0:
		_garden_need_refresh_left = 1.0
		_refresh_garden_water_bubble()

func _refresh_garden_water_bubble() -> void:
	garden_water_bubble.visible = garden_button.visible and Global.game.zen_garden.plants_need_water()

func _refresh_profile() -> void:
	var profile := Global.game.player_manager.current_profile
	var level_number := profile.adventure_level
	while level_number > 1 and Global.game.adventure_manager.get_definition(level_number) == null:
		level_number -= 1
	_adventure_definition = Global.game.adventure_manager.get_definition(level_number)
	var first_adventure := profile.finished_adventure_count == 0 and profile.adventure_level == 1
	start_adventure_button.visible = first_adventure
	adventure_button.visible = not first_adventure
	if not first_adventure:
		adventure_button.configure(_adventure_definition.area if _adventure_definition != null else 1,
			_adventure_definition.sub_level if _adventure_definition != null else 1)
	username_label.text = "" if Global.game.player_manager.needs_initial_name else profile.display_name
	trophy.show_award(SunflowerTrophy.Award.Silver if profile.finished_adventure_count > 0 else SunflowerTrophy.Award.None,
		profile.finished_adventure_count)
	almanac_button.visible = profile.unlocks.has(&"almanac") or profile.finished_adventure_count > 0 or profile.adventure_level >= 15
	store_button.visible = profile.unlocks.has(&"carkeys") or profile.finished_adventure_count > 0 or profile.adventure_level >= 25
	garden_button.visible = profile.unlocks.has(&"watering_can") or profile.finished_adventure_count > 0 or profile.adventure_level >= 45
	_refresh_garden_water_bubble()
	minigames_button.self_modulate = Color.WHITE if _is_mode_unlocked(&"minigames") else Color(0.5, 0.5, 0.5)
	puzzle_button.self_modulate = Color.WHITE if _is_mode_unlocked(&"puzzle") else Color(0.5, 0.5, 0.5)
	survival_button.self_modulate = Color.WHITE if _is_mode_unlocked(&"survival") else Color(0.5, 0.5, 0.5)

func _is_mode_unlocked(mode: StringName) -> bool:
	var profile := Global.game.player_manager.current_profile
	return profile.finished_adventure_count > 0 or profile.unlocks.has(mode)

func _show_mode_locked(mode_name: String) -> void:
	var message: String
	match mode_name:
		"生存模式": message = "进行更多新冒险来解锁生存模式。"
		"迷你游戏": message = "进行更多新冒险来解锁迷你游戏。"
		"解谜模式": message = "进行更多新冒险来解锁解谜模式。"
		_: message = "未解锁！"
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": "未解锁！",
		"content": message,
		"button_count": 1,
		"button_text": "确定",
	}) as Dialog
	dialog.single_button_pressed.connect(func() -> void: Global.ui_manager.close_panel_instance(dialog))

func on_wood_board_2_button_pressed():
	if Global.game == null or Global.game.player_manager == null: return
	if Global.ui_manager.get_panel(&"select_player_menu") == null:
		Global.ui_manager.open_panel(&"select_player_menu")

func _on_adventure_button_pressed():
	if _phase != Phase.Ready or _adventure_definition == null:
		return
	_phase = Phase.Starting
	_set_buttons_disabled(true)
	for decoration in find_children("*", "Node2D", true, false):
		if decoration is MenuDecoration:
			decoration.set_process_input(false)
	# 延迟音效与跳转由菜单动画驱动，菜单被销毁时不会留下异步回调。
	Global.audio_manager.bgm_player.stop()
	Global.audio_manager.play_sfx(&"losemusic")
	Global.audio_manager.play_sfx(&"dirt_rise")
	hand.show()
	hand_animation_player.play(&"Rise")
	animation_player.play(&"adventure_start")

func _play_start_laugh() -> void:
	Global.audio_manager.play_sfx(&"evillaugh")

func _on_menu_animation_finished(animation: StringName) -> void:
	if animation == &"adventure_start" and _phase == Phase.Starting:
		Global.game.level_manager.enter_level(_adventure_definition.id)

func _set_buttons_disabled(disabled: bool) -> void:
	for button in find_children("*", "BaseButton", true, false):
		if achievement_scene.is_ancestor_of(button):
			continue
		(button as BaseButton).disabled = disabled


func _exit_tree() -> void:
	if _achievement_tween != null:
		_achievement_tween.kill()


func _on_achievement_pressed() -> void:
	if _phase != Phase.Ready:
		return
	achievement_scene.reset_scroll()
	_slide_achievements(true)


func _on_achievement_back_requested() -> void:
	if _phase == Phase.ViewingAchievements:
		_slide_achievements(false)


func _slide_achievements(opening: bool) -> void:
	_phase = Phase.SwitchingAchievements
	_set_buttons_disabled(true)
	for decoration in find_children("*", "Node2D", true, false):
		if decoration is MenuDecoration:
			decoration.set_process_input(false)
	_achievement_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var distance := -size.y if opening else size.y
	for child in get_children():
		if child is Control:
			_achievement_tween.tween_property(child, "position:y", child.position.y + distance, 0.65)
	_achievement_tween.chain().tween_callback(func() -> void:
		achievement_scene.position.y = 0.0 if opening else size.y
		achievement_scene.size = size
		_phase = Phase.ViewingAchievements if opening else Phase.Ready
		if not opening:
			achievement_scene.reset_scroll()
			_set_buttons_disabled(false)
			for decoration in find_children("*", "Node2D", true, false):
				if decoration is MenuDecoration and decoration.kind == MenuDecoration.Kind.Flower:
					decoration.set_process_input(true))

func _on_survival_button_pressed():
	if not _is_mode_unlocked(&"survival"):
		_show_mode_locked("生存模式")
		return
	Global.scene_manager.change_scene(&"survival_menu")

func _on_minigames_button_pressed() -> void:
	if not _is_mode_unlocked(&"minigames"):
		_show_mode_locked("迷你游戏")
		return
	_show_mode_coming_soon("迷你游戏")

func _on_puzzle_button_pressed() -> void:
	if not _is_mode_unlocked(&"puzzle"):
		_show_mode_locked("解谜模式")
		return
	_show_mode_coming_soon("解谜模式")

func _show_mode_coming_soon(mode_name: String) -> void:
	var dialog := Global.ui_manager.open_panel(&"dialog", {
		"title": mode_name,
		"content": "敬请期待",
		"button_count": 1,
		"button_text": "确认",
	}) as Dialog
	dialog.single_button_pressed.connect(func() -> void: Global.ui_manager.close_panel_instance(dialog))

func _on_options_button_pressed():
	Global.ui_manager.open_panel("options_menu")

func _on_help_button_pressed():
	Global.scene_manager.change_scene(&"help")

func _on_quit_button_pressed():
	var dialog := Global.ui_manager.open_panel("dialog", {
		"title": "退出",
		"content": "确定要退出游戏吗？",
		"button_count": 2,
		"button_text": ["退出游戏", "取消"]
	}) as Dialog
	dialog.left_button_pressed.connect(get_tree().quit)
	dialog.right_button_pressed.connect(func(): Global.ui_manager.close_panel_instance(dialog))

func _on_almanac_button_pressed():
	Global.ui_manager.open_panel("almanac")

func _on_store_button_pressed() -> void:
	Global.scene_manager.change_scene("store")

## 主菜单进入已经解锁的温室。
func _on_garden_button_pressed() -> void:
	Global.scene_manager.change_scene(&"vanilla:greenhouse")

func _bind_button_audio() -> void:
	for child in find_children("*", "BaseButton", true, false):
		var button := child as BaseButton
		if achievement_scene.is_ancestor_of(button): continue
		var large := button in [start_adventure_button, adventure_button, minigames_button, puzzle_button, survival_button]
		LawnAudio.button(button, &"gravebutton" if large else &"tap")
		button.mouse_entered.connect(func() -> void:
			if button.disabled: return
			if button == minigames_button and not _is_mode_unlocked(&"minigames"): return
			if button == puzzle_button and not _is_mode_unlocked(&"puzzle"): return
			if button == survival_button and not _is_mode_unlocked(&"survival"): return
			Global.audio_manager.play_sfx(&"bleep")
		)
