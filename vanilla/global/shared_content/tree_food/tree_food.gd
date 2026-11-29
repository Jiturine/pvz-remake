class_name TreeFood extends Entity
## 智慧树施肥动画。

signal fertilize

@export var animation_player: AnimationPlayer


func start_use() -> void:
	animation_player.animation_finished.connect(_on_fertilize, CONNECT_ONE_SHOT)
	animation_player.play(&"Play")
	animation_player.advance(0.0)


func _on_fertilize(_animation: StringName) -> void:
	fertilize.emit()
	queue_free()
