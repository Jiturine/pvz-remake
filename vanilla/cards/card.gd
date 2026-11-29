class_name Card extends Control
## 卡片UI类

## 卡片被点击时触发
signal card_pressed

## 卡片冷却结束时触发
signal cooldown_finished

## 禁用的卡片仍接收点击，用于不可撤销的选卡警告。
signal blocked_pressed

## 选择模仿目标时使用的背景图。
@export var washed_background: Texture2D

## 卡片植物画像
@export var portrait: TextureRect

## 卡片植物画像材质
@export var portrait_material: ShaderMaterial

## 指示箭头
@export var down_arrow_texture: Texture2D

## 卡片背景
@export var background: TextureRect

## 用于触发点击事件的按钮
@export var button: Button

## 阳光花费标签
@export var cost_node: Label

## 是否显示卡面费用
@export var show_cost := true

## 冷却遮罩层
@export var cool_down_bar: ProgressBar

## 卡片的id，由 CardManager 在创建时注入。
var card_id: StringName
var card_name: String
var tooltip: String

## 卡片对应的entity实例id
var card_entity: StringName
var entity_scenario: StringName = &"classic"
var preview_scene: PackedScene

## 卡片的冷却
var cool_down: float = 0.0

## 新局开始时的冷却时间，与种植后的冷却独立。
var initial_cool_down: float = 0.0

## 卡片花费
var base_cost: int = -1
var costs_sun := true
var cost: int = 0

var _blockers: Dictionary[StringName, bool] = {}

var _unrecommended := false

var enabled: bool:
	get:
		return _blockers.is_empty()

var is_in_cooldown: bool = false

var _cool_down_timer: float = 0.0
var _cool_down_duration: float = 0.0
var _original_background: Texture2D
var _tutorial_arrow: TextureRect
var _flash_tween: Tween

static var enabled_color: Color = Color.WHITE

static var disabled_color: Color = Color(0.5, 0.5, 0.5, 1)

@export var hover_tooltip: HoverTooltip
var _tooltip_override: String
var _has_tooltip_override := false
var _tooltip_allowed := true
var _battle_tooltip := false
var _hover_warning := ""

func _ready():
	button.mouse_entered.connect(_on_tooltip_mouse_entered)
	button.mouse_exited.connect(_on_tooltip_mouse_exited)
	button.button_down.connect(_on_tooltip_mouse_exited)
	button.gui_input.connect(_on_tooltip_gui_input)
	visibility_changed.connect(_on_tooltip_mouse_exited)
	tooltip_text = ""
	_refresh_hover_tooltip()
	hover_tooltip.hide_tooltip()
	_refresh_cool_down_range()
	cool_down_bar.value = _cool_down_timer
	cost_node.text = str(cost)
	cost_node.visible = show_cost
	_apply_enabled_visual()

func _process(delta: float):
	if _cool_down_timer > 0.0:
		_cool_down_timer -= delta
		cool_down_bar.value = maxf(_cool_down_timer, 0.0)
		if _cool_down_timer <= 0.0:
			_cool_down_timer = 0.0
			is_in_cooldown = false
			_refresh_cool_down_range()
			set_blocked(&"cooldown", false)
			cooldown_finished.emit()

func save() -> Dictionary:
	return {
		"card_id": card_id,
		"card_name": card_name,
		"tooltip": tooltip,
		"card_entity": card_entity,
		"entity_scenario": entity_scenario,
		"costs_sun": costs_sun,
		"base_cost": base_cost,
		"cost": cost,
		"cool_down": cool_down,
		"initial_cool_down": initial_cool_down,
		"cool_down_duration": _cool_down_duration,
		"show_cost": show_cost,
		"is_in_cooldown": is_in_cooldown,
		"cool_down_timer": _cool_down_timer,
	}

func restore(data: Dictionary) -> void:
	card_id = StringName(data["card_id"])
	card_name = data.get("card_name", card_name)
	tooltip = data.get("tooltip", tooltip)
	# 旧保龄球快照把装配情境存进了实体字段。
	card_entity = StringName(data["card_entity"])
	entity_scenario = StringName(data.get("entity_scenario", entity_scenario))
	if not data.has("entity_scenario") and card_entity in [&"wallnut_bowling", &"explode_o_nut"]:
		entity_scenario = card_entity
		card_entity = &"wallnut"
	costs_sun = data.get("costs_sun", costs_sun)
	base_cost = data.get("base_cost", base_cost)
	cost = data["cost"]
	cool_down = data["cool_down"]
	initial_cool_down = data.get("initial_cool_down", initial_cool_down)
	_cool_down_duration = data.get("cool_down_duration", cool_down)
	show_cost = data["show_cost"]
	_blockers.clear()
	is_in_cooldown = data.get("is_in_cooldown", false)
	_cool_down_timer = maxf(data.get("cool_down_timer", 0.0), 0.0)
	_refresh_cool_down_range()
	cool_down_bar.value = _cool_down_timer
	cost_node.text = str(cost)
	cost_node.visible = show_cost
	set_blocked(&"cooldown", is_in_cooldown)
	# 清空禁用因素后，即使冷却因素没有变化也要同步按钮与卡面。
	_apply_enabled_visual()

## 在植物原有卡面上启用或关闭模仿者褪色效果。
func set_imitater_washed(enabled_washed: bool) -> void:
	portrait.material = portrait_material if enabled_washed else null
	if enabled_washed:
		_original_background = background.texture
		var less := Imitater.uses_less_washed_out(card_entity)
		portrait_material.set_shader_parameter("washed_out_luminosity", 1.2 if less else 1.8)
		portrait_material.set_shader_parameter("washed_out_saturation", 0.3 if less else 0.2)
	portrait_material.set_shader_parameter("washed_out_strength", 1.0 if enabled_washed else 0.0)
	background.texture = washed_background if enabled_washed else _original_background

func disable():
	set_blocked(&"manual", true)

func enable():
	set_blocked(&"manual", false)

## 设置卡片由于某一因素的禁用状态
func set_blocked(source: StringName, blocked: bool) -> void:
	if _blockers.has(source) == blocked:
		return
	if blocked:
		_blockers[source] = true
	else:
		_blockers.erase(source)
	_apply_enabled_visual()
	_refresh_hover_tooltip()

func is_blocked_by(source: StringName) -> bool:
	return _blockers.has(source)

func fill_cooldown():
	cool_down_bar.max_value = cool_down
	cool_down_bar.value = cool_down
	set_blocked(&"placement", true)

func reset_cooldown():
	_cool_down_timer = 0.0
	_cool_down_duration = 0.0
	is_in_cooldown = false
	_refresh_cool_down_range()
	cool_down_bar.value = 0
	set_blocked(&"placement", false)
	set_blocked(&"cooldown", false)

func start_cooldown(duration: float = -1.0):
	var remaining := cool_down if duration < 0.0 else duration
	if remaining <= 0.0:
		reset_cooldown()
		return
	_cool_down_duration = remaining
	_cool_down_timer = remaining
	is_in_cooldown = true
	_refresh_cool_down_range()
	cool_down_bar.value = remaining
	set_blocked(&"placement", false)
	set_blocked(&"cooldown", true)

func set_background_modulate(color: Color):
	background.modulate = color

## 在卡片下方显示箭头
func show_tutorial_arrow() -> void:
	if _tutorial_arrow != null:
		return
	_tutorial_arrow = TextureRect.new()
	_tutorial_arrow.name = "TutorialArrow"
	_tutorial_arrow.texture = down_arrow_texture
	_tutorial_arrow.modulate = Color(1.0, 0.9, 0.4)
	_tutorial_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_arrow.size = down_arrow_texture.get_size()
	_tutorial_arrow.pivot_offset = down_arrow_texture.get_size() * 0.5
	_tutorial_arrow.scale.y = -1.0
	_tutorial_arrow.position = Vector2(25.0, 80.0) - down_arrow_texture.get_size() * 0.5
	add_child(_tutorial_arrow)

	var start_y := _tutorial_arrow.position.y
	var tween := _tutorial_arrow.create_tween().set_loops()
	tween.tween_property(_tutorial_arrow, "position:y", start_y + 10.0, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_tutorial_arrow, "position:y", start_y, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## 移除当前卡片的箭头
func hide_tutorial_arrow() -> void:
	if _tutorial_arrow == null:
		return
	_tutorial_arrow.queue_free()
	_tutorial_arrow = null

func _on_button_pressed():
	card_pressed.emit()

func set_displayed_cost(value: int) -> void:
	cost = value
	cost_node.text = str(cost)


func play_ready_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_set_glow(0.0)
	_flash_tween = create_tween()
	# 原版 25 帧：前 40% 渐亮，后 60% 渐暗。
	_flash_tween.tween_method(_set_glow, 0.0, 1.0, 0.1)
	_flash_tween.tween_method(_set_glow, 1.0, 0.0, 0.15)

func _set_glow(v: float):
	background.material.set_shader_parameter("glow_intensity", v)

func _refresh_cool_down_range() -> void:
	cool_down_bar.max_value = _cool_down_duration if is_in_cooldown else cool_down
	# 进度条的最小值与最大值相等时会画满，零冷却卡应隐藏遮罩。
	cool_down_bar.visible = cool_down_bar.max_value > cool_down_bar.min_value

func _apply_enabled_visual() -> void:
	if background:
		background.modulate = enabled_color if enabled else disabled_color
		if _unrecommended:
			background.modulate *= Color(115.0 / 255.0, 115.0 / 255.0, 115.0 / 255.0, 1.0)
	if button:
		# 手持卡仍可点击取消；未持有的禁用卡片照常拦截。
		button.disabled = not enabled and not (is_blocked_by(&"placement") and not is_blocked_by(&"level"))

## 不推荐仅改变卡面颜色，不阻止选择。
func set_unrecommended(value: bool) -> void:
	if _unrecommended == value:
		return
	_unrecommended = value
	_apply_enabled_visual()

## 设置自定义悬停提示文字。
func set_hover_text(value: String) -> void:
	_tooltip_override = value
	_has_tooltip_override = true
	if is_instance_valid(hover_tooltip):
		_refresh_hover_tooltip()

## 由战斗界面设置环境警告，冷却与阳光警告在卡片内按优先级覆盖。
func set_battle_tooltip(warning: String = "") -> void:
	if _battle_tooltip and _hover_warning == warning:
		return
	_battle_tooltip = true
	_hover_warning = warning
	_refresh_hover_tooltip()

## 选卡仍显示短介绍，并附加场地或锁定警告。
func set_selection_tooltip(warning: String = "") -> void:
	if not _battle_tooltip and _hover_warning == warning and is_node_ready():
		return
	_battle_tooltip = false
	_hover_warning = warning
	_refresh_hover_tooltip()

func _refresh_hover_tooltip() -> void:
	if not is_instance_valid(hover_tooltip):
		return
	var warning := _hover_warning
	if _battle_tooltip:
		if is_in_cooldown or is_blocked_by(&"placement"):
			warning = "重新装填中..."
		elif is_blocked_by(&"affordability"):
			warning = "没有足够的阳光"
	if _has_tooltip_override and not _battle_tooltip and warning.is_empty():
		hover_tooltip.set_text(_tooltip_override)
	else:
		var lines: PackedStringArray = [card_name]
		if not warning.is_empty():
			lines.append("[color=red]%s[/color]" % warning)
		if not _battle_tooltip and not tooltip.is_empty():
			lines.append(tooltip)
		hover_tooltip.set_text("\n".join(lines))

## 允许悬停时显示提示。
func show_tooltip() -> void:
	_tooltip_allowed = true
	if is_instance_valid(hover_tooltip) and button.is_hovered():
		hover_tooltip.show_tooltip()

## 隐藏提示，直到再次允许显示。
func hide_tooltip() -> void:
	_tooltip_allowed = false
	if is_instance_valid(hover_tooltip):
		hover_tooltip.hide_tooltip()

## 闪烁悬停提示文字。
func flash_tooltip(times: int = 3) -> void:
	hover_tooltip.flash(times)

## 实际命中由按钮的鼠标信号决定，遮挡时会触发离开。
func _on_tooltip_mouse_entered() -> void:
	if _tooltip_allowed and button.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_refresh_hover_tooltip()
		hover_tooltip.show_tooltip()

func _on_tooltip_mouse_exited() -> void:
	hover_tooltip.hide_tooltip()

func get_hover_text() -> String:
	return card_name if tooltip.is_empty() else "%s\n%s" % [card_name, tooltip]

func _on_tooltip_gui_input(event: InputEvent) -> void:
	if button.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _battle_tooltip:
			Global.audio_manager.play_sfx(&"buzzer")
		blocked_pressed.emit()
