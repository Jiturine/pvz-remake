class_name Fertilizer extends Entity
## 肥料

signal fertilize

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

## 从头播放施肥，效果由已有方法轨道触发。
func start_use() -> void:
	animation_player.active = true
	animation_tree.active = true
	animation_tree.set("parameters/TimeSeek/seek_request", 0.0)
	animation_tree.advance(0)

func _on_fertilize():
	fertilize.emit()
	queue_free()
