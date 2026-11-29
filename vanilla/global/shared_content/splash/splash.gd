class_name Splash extends Entity
## 入水水花效果

@export var animation_player: AnimationPlayer

@export var animation_tree: AnimationTree

var animation_time := 0.0

func _ready() -> void:
	animation_tree.active = true
	animation_tree.set("parameters/TimeSeek/seek_request", animation_time)

func _process(delta: float) -> void:
	animation_time += delta
	if animation_time >= animation_player.get_animation(&"Splash").length:
		queue_free()

func configure(visual_scale: Vector2, render_z: int) -> void:
	scale = visual_scale
	z_as_relative = false
	z_index = render_z

func save() -> Dictionary:
	var data := super.save()
	data["animation_time"] = animation_time
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_time = data.get("animation_time", animation_time)
	animation_tree.set("parameters/TimeSeek/seek_request", animation_time)
