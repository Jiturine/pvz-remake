class_name DroppedNote extends DroppedAward
## 僵尸纸条奖励

func _play_pickup() -> void:
	Global.audio_manager.play_sfx(&"tap2")
	_spawn_pickup_effect(&"starburst")
	_spawn_pickup_effect(&"present_pickup")
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.15)
	fade.tween_callback(queue_free)

func _spawn_pickup_effect(effect_id: StringName) -> void:
	var effect := Global.entity_registry.create(effect_id, &"classic") as Node2D
	var board := context as Board
	board.add_effect(effect, global_position)
	effect.z_as_relative = false
	effect.z_index = 2001
