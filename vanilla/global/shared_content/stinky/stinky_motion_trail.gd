class_name StinkyMotionTrail extends Node2D
## 缓存分层精灵的姿势，用于短暂的运动残影。

@export var source_root: Node2D
var emitting := false
const FRAME_COUNT := 12
const SAMPLE_INTERVAL := 0.01
var _sample_time := 0.0
var _frames: Array[Array] = []

func _process(delta: float) -> void:
	_sample_time += delta
	if not emitting:
		if not _frames.is_empty():
			_frames.clear()
			queue_redraw()
		return
	if _sample_time < SAMPLE_INTERVAL:
		return
	var samples := mini(int(_sample_time / SAMPLE_INTERVAL), FRAME_COUNT)
	_sample_time = fmod(_sample_time, SAMPLE_INTERVAL)
	var pose: Array = []
	for sprite in source_root.find_children("*", "Sprite2D", true, false):
		if sprite.is_visible_in_tree() and sprite.texture != null:
			var rect: Rect2 = sprite.get_rect()
			pose.append({
				"transform": global_transform.affine_inverse() * sprite.global_transform,
				"rect": rect, "texture": sprite.texture,
			})
	for index in samples:
		_frames.push_front(pose)
	while _frames.size() > FRAME_COUNT:
		_frames.pop_back()
	queue_redraw()

func _draw() -> void:
	for index in range(_frames.size() - 1, 0, -1):
		if index % 2 == 0:
			continue
		var alpha := lerpf(64.0, 16.0, float(index) / float(FRAME_COUNT - 1)) / 255.0
		for item in _frames[index]:
			draw_set_transform_matrix(item.transform)
			draw_texture_rect(item.texture, item.rect, false, Color(1, 1, 1, alpha))
	draw_set_transform_matrix(Transform2D.IDENTITY)
