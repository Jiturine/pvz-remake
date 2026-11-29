class_name ModeUnlockPresent extends Entity
## 战斗中掉落的小游戏礼盒，只负责外观、点击和可保存的拾取状态。

## 玩家点击礼盒时发出
signal picked_up

## 礼盒主体。
@export var sprite: Sprite2D
## 拾取后显示的打开贴图。
@export var open_texture: Texture2D
## 点击区域。
@export var button: Button
## 可拾取时显示的光晕。
@export var pickup_glow: Sprite2D
## 可拾取时上下浮动的箭头。
@export var pickup_arrow: Sprite2D

## 是否已经领取。
var is_picked_up := false


func _ready() -> void:
	if not is_restoring:
		Global.audio_manager.play_sfx(&"chime")
	button.disabled = is_picked_up

## 显示或隐藏箭头提示
func set_pickup_hint_visible(value: bool) -> void:
	pickup_glow.visible = value
	pickup_arrow.visible = value
	if not value:
		return
	var start_y := pickup_arrow.position.y
	var tween := create_tween().set_loops()
	tween.tween_property(pickup_arrow, "position:y", start_y + 10.0, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(pickup_arrow, "position:y", start_y, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## 打开并领取礼盒
func collect() -> void:
	if is_picked_up:
		return
	is_picked_up = true
	button.disabled = true
	set_pickup_hint_visible(false)
	sprite.texture = open_texture
	Global.audio_manager.play_sfx(&"prize")
	picked_up.emit()

func save() -> Dictionary:
	var data := super.save()
	data["picked_up"] = is_picked_up
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	is_picked_up = bool(data.get("picked_up", false))
	if is_picked_up:
		sprite.texture = open_texture

func _on_reward_button_pressed() -> void:
	collect()
