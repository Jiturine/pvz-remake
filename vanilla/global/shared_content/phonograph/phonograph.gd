class_name Phonograph extends Entity
## 留声机

## 工具效果轨道触发时发出
signal play

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

## 从头播放使用动画
func start_use() -> void:
	animation_player.active = true
	animation_tree.active = true
	animation_tree.set(&"parameters/TimeSeek/seek_request", 0.0)
	animation_tree.advance(0.0)

# 动画方法轨道入口。
func _on_play() -> void:
	play.emit()
	queue_free()
