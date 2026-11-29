class_name CatapultCharred extends Entity
## 投篮车的焦黑散架动画

var animation_time_scale := 0.0
var age := 0.0
var lifetime := 2.416667

@export var animation_tree: AnimationTree

func _ready() -> void:
	if animation_time_scale <= 0.0:
		animation_time_scale = randf_range(0.9, 1.1)
	_apply_animation()

func _process(delta: float) -> void:
	age += delta
	if age >= lifetime / animation_time_scale:
		queue_free()

func save() -> Dictionary:
	var data := super.save()
	data["animation_time_scale"] = animation_time_scale
	data["age"] = age
	data["lifetime"] = lifetime
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_time_scale = data.get("animation_time_scale", animation_time_scale)
	age = data.get("age", age)
	lifetime = data.get("lifetime", lifetime)
	_apply_animation()

func _apply_animation() -> void:
	animation_tree.set("parameters/TimeScale/scale", animation_time_scale)
	animation_tree.set("parameters/TimeSeek/seek_request", age * animation_time_scale)
