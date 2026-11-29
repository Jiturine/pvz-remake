class_name DroppedAwardMovementComponent extends DroppedItemMovementComponent
## 普通奖励领取后停止抛落

func _process(delta: float) -> void:
	var award = get_parent()
	if award.is_picked_up or award.is_queued_for_deletion():
		return
	super._process(delta)
	_keep_in_view()

func create_from_drop(origin: Vector2) -> void:
	var bounds := _visible_bounds()
	var safe_origin := origin.clamp(bounds.position, bounds.end) if origin.is_finite() else bounds.get_center()
	super.create_from_drop(safe_origin)
	_keep_in_view()

## 使用当前画布换算，兼容镜头偏移和奖励所在的 CanvasLayer。
func _visible_bounds() -> Rect2:
	var item := get_parent() as Node2D
	var viewport_size := item.get_viewport_rect().size
	var safe_rect := Rect2(Vector2(80, 130), viewport_size - Vector2(160, 210))
	return item.get_canvas_transform().affine_inverse() * safe_rect

func _keep_in_view() -> void:
	var item := get_parent() as Node2D
	var bounds := _visible_bounds()
	item.global_position = item.global_position.clamp(bounds.position, bounds.end)
	ground_y = clampf(ground_y, bounds.position.y, bounds.end.y)
