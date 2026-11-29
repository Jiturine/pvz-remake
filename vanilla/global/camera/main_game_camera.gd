class_name MainGameCamera extends Camera2D
## 主战场相机，可施加屏幕后处理效果

## 全屏闪光使用的矩形
@export var flash_overlay: ColorRect

var _flash_material: ShaderMaterial

var _shake_tween: Tween

var _flash_tween: Tween

func _ready() -> void:
	_flash_material = flash_overlay.material as ShaderMaterial
	assert(_flash_material != null and _flash_material.shader != null,
		"屏幕后处理 ColorRect 需要有效的 ShaderMaterial。")
	flash_overlay.visible = false
	_flash_material.set_shader_parameter("effect_strength", 0.0)

## 闪屏效果，[param duration] 指定时间，[param from_color] 和 [param to_color] 指定起始颜色和渐变后颜色
func flash_screen(
		duration := 0.5,
		from_color := Color.WHITE,
		to_color := Color(0.6, 0.0, 0.4, 0.0)
) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	flash_overlay.visible = true
	_flash_material.set_shader_parameter("effect_color", from_color)
	_flash_material.set_shader_parameter("effect_strength", from_color.a)
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(value: float):
		_flash_material.set_shader_parameter("effect_color", from_color.lerp(to_color, value))
		_flash_material.set_shader_parameter("effect_strength", lerpf(from_color.a, to_color.a, value)), 0.0, 1.0, duration)
	_flash_tween.tween_callback(func(): flash_overlay.visible = false)

## 屏幕震动效果，[param amplitude] 指定振幅，[param duration] 指定持续时间
func shake(amplitude: Vector2, duration: float) -> void:
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	offset = Vector2.ZERO
	_shake_tween = create_tween()
	var steps := 6
	for index in steps:
		var sign_value := 1.0 if index % 2 == 0 else -1.0
		_shake_tween.tween_property(self, "offset", amplitude * sign_value, duration / float(steps))
	_shake_tween.tween_property(self, "offset", Vector2.ZERO, duration / float(steps))

## 相机移动到指定位置，[param duration] 指定持续时间
func move_to(target_pos: Vector2, duration: float):
	var tween = create_tween()

	tween.tween_property(self, "global_position", target_pos, duration)\
		 .set_trans(Tween.TRANS_SINE)\
		 .set_ease(Tween.EASE_IN_OUT)

	await tween.finished

func move_to_zombie(duration: float):
	await move_to(global_position + Vector2(334, 0), duration)

func move_back(duration: float):
	await move_to(global_position + Vector2(-334, 0), duration)
