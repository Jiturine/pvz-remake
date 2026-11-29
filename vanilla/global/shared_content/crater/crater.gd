class_name Crater extends Entity
## 弹坑

## 弹坑在不同场景中的外观表现
enum Surface {
	LAWN_DAY,
	LAWN_NIGHT,
	POOL_DAY,
	POOL_NIGHT,
	ROOF_LEFT,
	ROOF_CENTER,
}

const FINAL_FADE_DURATION := 0.25

## 存活时间
var lifetime := 180.0

@export var sprite: Sprite2D
@export var crater_texture: Texture2D
@export var fading_texture: Texture2D
@export var roof_left_texture: Texture2D
@export var roof_center_texture: Texture2D
@export var water_day_texture: Texture2D
@export var water_night_texture: Texture2D

var surface := Surface.LAWN_DAY

var lifetime_left := lifetime

## 水面弹坑浮动周期
var water_animation_period := 2.0

var water_animation_time := 0.0

func _ready() -> void:
	if not is_restoring:
		lifetime_left = lifetime
		water_animation_period = randf_range(1.9, 2.1)
	_apply_appearance()

func _process(delta: float) -> void:
	lifetime_left = maxf(lifetime_left - delta, 0.0)
	water_animation_time = fmod(water_animation_time + delta, water_animation_period)
	_apply_appearance()
	if lifetime_left <= 0.0:
		queue_free()

func configure(p_surface: Surface) -> void:
	surface = p_surface
	if is_inside_tree():
		_apply_appearance()

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"surface": surface,
		"lifetime": lifetime,
		"lifetime_left": lifetime_left,
		"water_animation_period": water_animation_period,
		"water_animation_time": water_animation_time,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	surface = data.get("surface", surface)
	lifetime = data.get("lifetime", lifetime)
	lifetime_left = data.get("lifetime_left", lifetime)
	water_animation_period = data.get("water_animation_period", water_animation_period)
	water_animation_time = data.get("water_animation_time", water_animation_time)
	_apply_appearance()

func _apply_appearance() -> void:
	var fading := lifetime_left <= lifetime * 0.5
	var base_position := Vector2(-3.0, -12.5)
	match surface:
		Surface.LAWN_DAY:
			sprite.texture = fading_texture if fading else crater_texture
			sprite.frame = 0
		Surface.LAWN_NIGHT:
			sprite.texture = fading_texture if fading else crater_texture
			sprite.frame = 1
		Surface.POOL_DAY, Surface.POOL_NIGHT:
			sprite.texture = water_night_texture if surface == Surface.POOL_NIGHT else water_day_texture
			sprite.frame = 1 if fading else 0
			base_position.y += sin(water_animation_time * TAU / water_animation_period) * 2.0
		Surface.ROOF_LEFT:
			sprite.texture = roof_left_texture
			sprite.frame = 1 if fading else 0
			base_position += Vector2(16.0, -16.0)
		Surface.ROOF_CENTER:
			sprite.texture = roof_center_texture
			sprite.frame = 1 if fading else 0
			base_position += Vector2(18.0, -9.0)
	sprite.position = base_position
	sprite.modulate.a = clampf(lifetime_left / FINAL_FADE_DURATION, 0.0, 1.0)
