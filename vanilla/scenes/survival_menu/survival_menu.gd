class_name SurvivalMenu extends Control
## 生存模式选关界

@export var level_window: PackedScene

## 返回主菜单按钮。
@export var back_button: BaseButton

## 布局所有关卡窗口的容器
@export var windows_container: GridContainer

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"buttonclick")
	var player_manager := Global.game.player_manager
	var profile := player_manager.current_profile
	var survival := Global.game.survival_manager
	var definitions: Array[SurvivalLevelDefinition] = survival.definitions.values()
	var trophy_count := survival.get_trophy_count(profile)
	var added := _unlock_eligible_levels(player_manager, definitions, trophy_count)
	var unlock_animation_id: StringName
	for definition in definitions:
		if definition.id in added and definition.required_trophies > 0:
			unlock_animation_id = definition.id
	for definition in definitions:
		var window := level_window.instantiate() as LevelWindow
		windows_container.add_child(window)
		var locked := not profile.unlocks.has(definition.id)
		var record: int = profile.survival_records.get(definition.id, 0)
		var earned := definition.flag_goal > 0 and record >= definition.flag_goal
		var status := "最高%d面旗帜" % record if definition.flag_goal == 0 else ("已获奖杯" if earned else "")
		if locked:
			var needed := definition.required_trophies - trophy_count
			status = "还需%d座奖杯" % needed if needed > 0 else "未解锁"
		window.configure(definition.thumbnail, definition.get_display_name(), status,
			locked or definition.id == unlock_animation_id, earned)
		if definition.id == unlock_animation_id:
			window.play_unlock()
		window.selected.connect(_enter_level.bind(definition.id))


func _unlock_eligible_levels(player_manager: PlayerManager, definitions: Array[SurvivalLevelDefinition], trophy_count: int) -> Array[StringName]:
	var profile := player_manager.current_profile
	var added: Array[StringName] = []
	for definition in definitions:
		if trophy_count >= definition.required_trophies and not profile.unlocks.has(definition.id):
			profile.unlocks[definition.id] = true
			added.append(definition.id)
	if added.is_empty():
		return added
	var error := player_manager.save_current_profile()
	if error != OK:
		for id in added:
			profile.unlocks.erase(id)
		push_error("生存关解锁保存失败：%s" % error_string(error))
		return []
	player_manager.profile_changed.emit()
	return added


func _enter_level(id: StringName) -> void:
	if Global.game.player_manager.current_profile.unlocks.has(id):
		Global.game.level_manager.enter_level(id)

func _go_back() -> void:
	Global.scene_manager.change_scene(&"start_menu")

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_go_back()
		get_viewport().set_input_as_handled()
