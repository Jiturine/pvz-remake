class_name GardenFlowerPot extends Entity
## 禅境花园的花盆

@export var plant_marker: Marker2D
@export var happy_glow: Sprite2D
@export_range(0.0, 1.0) var glow_min_alpha := 0.5
@export_range(0.0, 1.0) var glow_max_alpha := 1.0
@export var glow_period := 1.25
@export var pot_top: Sprite2D
@export var dry_texture: Texture2D
@export var watered_texture: Texture2D

var _glow_time := 0.0

func _process(delta: float) -> void:
	if happy_glow.visible:
		_glow_time += delta
		var phase := 0.5 + 0.5 * cos(_glow_time * TAU / glow_period)
		happy_glow.self_modulate.a = lerpf(glow_min_alpha, glow_max_alpha, phase)

func set_happy(value: bool) -> void:
	if happy_glow.visible == value:
		return
	happy_glow.visible = value
	if value:
		_glow_time = 0.0
		happy_glow.self_modulate.a = glow_max_alpha


func set_watered(value: bool) -> void:
	pot_top.texture = watered_texture if value else dry_texture
