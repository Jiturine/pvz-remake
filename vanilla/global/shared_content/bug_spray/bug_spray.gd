class_name BugSpray extends Entity
## 杀虫剂

## 效果触发时发出
signal spray

@export var animation_tree: AnimationTree

@export var animation_player: AnimationPlayer

## 播放使用动画
func start_use() -> void:
	animation_player.active = true
	animation_tree.active = true
	animation_tree.set(&"parameters/TimeSeek/seek_request", 0.0)
	animation_tree.advance(0.0)

# 动画方法轨道入口。
func _on_spray() -> void:
	spray.emit()
	queue_free()
