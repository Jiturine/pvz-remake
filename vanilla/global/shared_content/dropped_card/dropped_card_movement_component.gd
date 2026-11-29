class_name DroppedCardMovementComponent extends DroppedItemMovementComponent
## 卡牌的屏幕边界、低抛与超时消失。

const FADE_DURATION := 0.15
## 与屏幕左右边缘的间距；零表示不限制。
var screen_edge_margin := 55.0
## 落地后是否会超时消失；关卡最终奖励应关闭该选项。
var expires := true
## 落地后的剩余停留时间。
var lifetime_left := 7.5
## 开始消失前是否按一次性种子包的方式闪烁。
var blink_before_expiry := false
# 用于计算与原版 disappear counter 对应的闪烁相位。
var _lifetime_duration := 7.5

var _fade_left := FADE_DURATION


## 从指定位置高抛局内卡包。
func create_from_drop(origin: Vector2) -> void:
	super.create_from_drop(_clamp_to_visible_screen(origin))


## 罐子内容使用 COIN_MOTION_FROM_PLANT，不使用普通战利品的高抛轨迹。
func create_from_plant(origin: Vector2) -> void:
	var item = get_parent()
	item.global_position = _clamp_to_visible_screen(origin)
	velocity = Vector2(randf_range(-40.0, 40.0), randf_range(-340.0, -170.0))
	ground_y = item.global_position.y + 15.0 + randi_range(0, 19)
	expires = true
	lifetime_left = 15.0
	_lifetime_duration = 15.0
	blink_before_expiry = true


func _process(delta: float) -> void:
	var item = get_parent()
	if item.is_picked_up:
		return
	# 镜头或窗口尺寸在落地后发生变化时，也继续保证奖励处于可点击区域。
	item.global_position = _clamp_to_visible_screen(item.global_position)
	if not touch_ground:
		super._process(delta)
		item.global_position = _clamp_to_visible_screen(item.global_position)
		return
	if not expires:
		return
	lifetime_left = maxf(lifetime_left - delta, 0.0)
	var dimmed := blink_before_expiry and lifetime_left > 0.0 \
		and lifetime_left < 3.0 and fmod(_lifetime_duration - lifetime_left, 0.6) < 0.3
	var brightness := 192.0 / 255.0 if dimmed else 1.0
	item.modulate = Color(brightness, brightness, brightness, item.modulate.a)
	if lifetime_left > 0.0:
		return
	_fade_left = maxf(_fade_left - delta, 0.0)
	item.modulate.a = _fade_left / FADE_DURATION
	if _fade_left <= 0.0:
		item.queue_free()


func _clamp_to_visible_screen(world_position: Vector2) -> Vector2:
	if screen_edge_margin <= 0.0:
		return world_position
	var viewport := get_viewport()
	if viewport == null:
		return world_position
	var canvas_transform := viewport.get_canvas_transform()
	var screen_position := canvas_transform * world_position
	var visible_rect := viewport.get_visible_rect()
	screen_position.x = clampf(
		screen_position.x,
		visible_rect.position.x + screen_edge_margin,
		visible_rect.end.x - screen_edge_margin,
	)
	return canvas_transform.affine_inverse() * screen_position


func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"screen_edge_margin": screen_edge_margin,
		"expires": expires,
		"lifetime_left": lifetime_left,
		"fade_left": _fade_left,
		"blink_before_expiry": blink_before_expiry,
		"lifetime_duration": _lifetime_duration,
	})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	screen_edge_margin = data["screen_edge_margin"]
	expires = bool(data.get("expires", true))
	lifetime_left = float(data.get("lifetime_left", 7.5))
	_fade_left = float(data.get("fade_left", FADE_DURATION))
	blink_before_expiry = data.get("blink_before_expiry", false)
	_lifetime_duration = data.get("lifetime_duration", 7.5)
