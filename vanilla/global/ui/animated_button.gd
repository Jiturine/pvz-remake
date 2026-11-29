class_name AnimatedButton extends BaseButton
## 具有点击时位移效果的按钮

var original_pos: Vector2
var current_tween: Tween = null

func _ready():
	original_pos = position

func _on_button_down():
	if current_tween:
		current_tween.kill()
	current_tween = create_tween()
	var target_pos = original_pos + Vector2(2, 2)
	current_tween.tween_property(self, "position", target_pos, 0.1)

func _on_button_up() -> void:
	if current_tween:
		current_tween.kill()
	current_tween = create_tween()
	current_tween.tween_property(self, "position", original_pos, 0.1)
