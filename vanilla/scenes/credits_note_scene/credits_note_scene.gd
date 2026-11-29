class_name CreditsNoteScene extends Control
## 通关后僵尸邀请玩家观看制作名单的纸条

@export var fade_overlay: ColorRect

func _ready() -> void:
	Global.game.main_music_playback.stop_bgm()
	Global.audio_manager.play_sfx(&"paper")
	LawnAudio.buttons.call_deferred(self, &"tap")
	fade_overlay.show()
	create_tween().tween_property(fade_overlay, "color:a", 0.0, 1.8)

func _on_play_button_pressed() -> void:
	Global.scene_manager.change_scene(&"credits")

func _on_menu_button_pressed() -> void:
	Global.scene_manager.change_scene(&"start_menu")
