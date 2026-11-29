class_name BungeeCord extends Node2D
## 蹦极绳索

@export var cord: TextureRect

## 保持绳索底端位于本节点原点，只向上改变长度
func set_length(length: float) -> void:
	cord.offset_top = -maxf(length, 0.0)
	cord.offset_bottom = 0.0

## 把视口上边缘换算到绳索本地坐标，适应镜头和父节点缩放。
func extend_to_viewport_top() -> void:
	var transform := get_global_transform_with_canvas()
	var screen_top := Vector2(transform.origin.x, get_viewport_rect().position.y - 16.0)
	var local_top := transform.affine_inverse() * screen_top
	set_length(maxf(-local_top.y, 0.0))
