class_name Bobsled extends Zombie
## 独立的雪橇载具，仅管理车壳外观；承伤与小队联动由各自组件管理。

@export var rider_marker_0: Marker2D
@export var rider_marker_1: Marker2D
@export var rider_marker_2: Marker2D
@export var rider_marker_3: Marker2D
@export var bobsled_outside: Sprite2D
@export var bobsled_inside: Sprite2D

@export var bobsled_intact: Texture2D
@export var bobsled_broken_1: Texture2D
@export var bobsled_broken_2: Texture2D
@export var bobsled_broken_3: Texture2D

func _init() -> void:
	super._init()
	mirror_visual = false

## 根据雪橇剩余耐久切换原版四阶段外观。
func set_damage_stage(stage: int) -> void:
	bobsled_inside.visible = stage < 3
	match clampi(stage, 0, 3):
		0: bobsled_outside.texture = bobsled_intact
		1: bobsled_outside.texture = bobsled_broken_1
		2: bobsled_outside.texture = bobsled_broken_2
		3: bobsled_outside.texture = bobsled_broken_3
	bobsled_outside.show()
