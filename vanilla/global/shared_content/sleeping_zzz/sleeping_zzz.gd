class_name SleepingZzz extends Entity
## 植物的睡眠zzz粒子效果

@export var animation_player: AnimationPlayer

@export var animation_tree: AnimationTree

var playback_scale := 1.0

func save() -> Dictionary:
	var data := super.save()
	data["playback_scale"] = playback_scale
	data["animation_position"] = animation_tree.get("parameters/zzz/current_position")
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	playback_scale = data["playback_scale"]
	_apply_animation(data["animation_position"])

func setup() -> void:
	var animation := animation_player.get_animation(&"zzz")
	playback_scale = randf_range(0.5, 0.6666666666666666)
	_apply_animation(randf_range(0.0, 0.9) * animation.length)

func _apply_animation(animation_position: float) -> void:
	animation_tree.set("parameters/TimeScale/scale", playback_scale)
	animation_tree.set("parameters/TimeSeek/seek_request", animation_position)
	animation_tree.active = true
	if is_inside_tree():
		animation_tree.advance(0.0)
