class_name RainStorm extends Node2D
## 呈现双层雨幕与雷暴明暗的暴风雨

## 背景在 -10，战场在 -4，雨幕和雷暴分别在 -3 和 -2，局内卡栏最低在 -1。
const STORM_WORLD_LAYER := -4
const DEFAULT_WORLD_LAYER := 0

@export var near_rain: ColorRect

@export var far_rain: ColorRect

@export var storm_overlay: ColorRect

func _enter_tree() -> void:
	RenderingServer.viewport_set_canvas_stacking(
		get_viewport().get_viewport_rid(), get_world_2d().canvas, STORM_WORLD_LAYER, 0)


func _exit_tree() -> void:
	RenderingServer.viewport_set_canvas_stacking(
		get_viewport().get_viewport_rid(), get_world_2d().canvas, DEFAULT_WORLD_LAYER, 0)


func sync_weather(elapsed: float, darkness: float, whiteness: float) -> void:
	(near_rain.material as ShaderMaterial).set_shader_parameter("elapsed", elapsed)
	(far_rain.material as ShaderMaterial).set_shader_parameter("elapsed", elapsed)
	storm_overlay.material.set_shader_parameter("darkness", darkness)
	storm_overlay.material.set_shader_parameter("whiteness", whiteness)
