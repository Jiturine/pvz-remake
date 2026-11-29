class_name MenuDecoration extends Node2D
## 主菜单装饰播放：草叶循环、云朵间歇移动、花朵点击回应

enum Kind {
	Grass,
	Cloud,
	Flower,
}

@export var kind: Kind
@export var animation_player: AnimationPlayer
@export var timer: Timer
@export var animation: StringName
@export var flower_sprite: Sprite2D
@export var click_center: Vector2

var _flower_picked := false

func _ready() -> void:
	animation_player.play(animation)
	animation_player.advance(0.0)
	match kind:
		Kind.Grass:
			animation_player.pause()
			timer.start(0.5)
		Kind.Cloud:
			animation_player.speed_scale = 0.025
			# 原版用 -6000～2000cs 决定初始进度或等待，各朵云独立运行。
			var initial := randi_range(-6000, 2000)
			if initial < 0:
				animation_player.seek(-initial / 6000.0 * animation_player.current_animation_length, true)
			else:
				animation_player.pause()
				timer.start(maxf(initial / 100.0, 0.001))
		Kind.Flower:
			animation_player.pause()
	set_process_input(kind == Kind.Flower)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed \
			and not _flower_picked and is_visible_in_tree():
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if point.distance_to(click_center) >= 20.0:
			return
		_flower_picked = true
		animation_player.speed_scale = 1.2
		animation_player.play(animation)
		Global.audio_manager.play_sfx(&"limbs_pop")
		get_viewport().set_input_as_handled()

func _on_animation_finished(_name: StringName) -> void:
	if kind == Kind.Cloud:
		timer.start(randf_range(20.0, 40.0))

func _on_timer_timeout() -> void:
	if kind == Kind.Grass:
		animation_player.speed_scale = randf_range(0.15, 0.6)
		if not animation_player.is_playing():
			animation_player.play(animation)
		timer.start(randf_range(2.0, 4.0))
	elif kind == Kind.Cloud:
		animation_player.play(animation)
