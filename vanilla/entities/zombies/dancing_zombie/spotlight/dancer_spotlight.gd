class_name DancerSpotlight extends Node2D
## 舞王的聚光灯

@export var bottom: Sprite2D
@export var beam: Sprite2D

## 同步上下两层聚光灯的颜色
func set_light_color(color: Color) -> void:
	bottom.modulate = color
	beam.modulate = color
