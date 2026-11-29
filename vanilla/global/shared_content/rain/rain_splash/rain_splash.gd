class_name RainSplash extends Entity
## 雨滴落地时的水花

@export var animation_player: AnimationPlayer

@export var animation_tree: AnimationTree

## 当前动画时间，用于存档恢复。
var _age := 0.0
var _duration := 0.0


func _ready() -> void:
	_duration = animation_player.get_animation(&"Splash").length
	z_as_relative = false
	z_index = -1
	animation_tree.active = true
	animation_tree.set("parameters/TimeSeek/seek_request", _age)
	animation_tree.advance(0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()


func save() -> Dictionary:
	var data := super.save()
	data["age"] = _age
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	_age = data.get("age", 0.0)
