class_name AchievementScene extends Control
## 成就页面

## 返回到主菜单
signal back_requested

@export var scroll: ScrollContainer
@export var items: GridContainer
@export var more_button: TextureButton
@export var more_texture: Texture2D
@export var more_highlight: Texture2D
@export var top_texture: Texture2D
@export var top_highlight: Texture2D

## 可实例化的单个成就的图片和文字场景
@export var achievement_item_scene: PackedScene

var _scroll_tween: Tween

func _ready() -> void:
	scroll.get_v_scroll_bar().value_changed.connect(_on_scroll_value_changed)
	Global.game.achievement_manager.achievement_unlocked.connect(_on_achievement_unlocked)
	_refresh_items()

func _on_achievement_unlocked(_id: StringName) -> void:
	_refresh_items()

func _refresh_items() -> void:
	for item in items.get_children():
		items.remove_child(item)
		item.queue_free()
	for achievement in Global.game.achievement_manager.achievements.values():
		var item := achievement_item_scene.instantiate() as AchievementItem
		items.add_child(item)
		item.initialize(achievement, Global.game.achievement_manager.is_unlocked(achievement.id))

func reset_scroll() -> void:
	if _scroll_tween != null:
		_scroll_tween.kill()
	scroll.scroll_vertical = 0
	_on_scroll_value_changed(0)

func _scroll_to(value: int) -> void:
	if _scroll_tween != null:
		_scroll_tween.kill()
	var bar := scroll.get_v_scroll_bar()
	var target := clampi(value, 0, maxi(0, int(bar.max_value - bar.page)))
	_scroll_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_scroll_tween.tween_property(scroll, "scroll_vertical", target, 0.25)

func _on_back_pressed() -> void:
	back_requested.emit()

func _on_more_pressed() -> void:
	_scroll_to(0 if scroll.scroll_vertical > 0 else int(size.y * 0.8))

func _on_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _scroll_tween != null:
		_scroll_tween.kill()

func _on_scroll_value_changed(value: float) -> void:
	var at_top := value < 1.0
	more_button.texture_normal = more_texture if at_top else top_texture
	more_button.texture_hover = more_highlight if at_top else top_highlight
	more_button.texture_pressed = more_button.texture_hover
