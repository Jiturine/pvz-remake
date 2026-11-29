class_name BungeeTarget extends Node2D
## 落点标记的入场位置由携带者的下降进度驱动。

@export var sprite: Sprite2D

func set_drop_progress(progress: float) -> void:
	sprite.position = Vector2(30.0, -600.0) * (1.0 - clampf(progress, 0.0, 1.0))
