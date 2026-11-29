class_name RainCircle extends Entity
## 雨滴落在泳池水面上的涟漪

@export var animation_player: AnimationPlayer

@export var animation_tree: AnimationTree

# 保存实际播放时间，不用异步等待动画完成来维护不可恢复的流程。
var _age := 0.0
var _duration := 0.0

func _ready() -> void:
	_duration = animation_player.get_animation(&"Drop").length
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
