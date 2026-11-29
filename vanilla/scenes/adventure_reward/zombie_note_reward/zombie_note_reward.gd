class_name ZombieNoteReward extends AdventureRewardScene
## 僵尸便签奖励

## 奖励页背景
@export var background: TextureRect

## 便签页标题
@export var title_label: Label

## 便签纸张
@export var note_image: TextureRect

## 便签正文图片
@export var note_overlay: TextureRect

## 入场时覆盖画面的黑色遮罩
@export var fade_overlay: ColorRect

## 继续按钮
@export var continue_button: Button

## 主菜单按钮
@export var menu_button: Button

func _ready() -> void:
	Global.audio_manager.play_sfx(&"paper")
	LawnAudio.buttons.call_deferred(self, &"tap")
	if reward == null:
		push_error("ZombieNoteReward: 缺少奖励定义。")
		return
	var note_reward := reward as ZombieNoteRewardDefinition
	if note_reward == null:
		push_error("ZombieNoteReward: 奖励不是僵尸便签。")
		return
	if reward.background_texture:
		background.texture = reward.background_texture
	title_label.text = reward.title
	note_image.texture = note_reward.detail_texture
	note_image.size = note_reward.detail_texture.get_size()
	note_overlay.texture = note_reward.detail_overlay_texture
	note_overlay.position = note_image.position + note_reward.detail_overlay_offset
	note_overlay.size = note_reward.detail_overlay_texture.get_size()
	fade_overlay.show()
	create_tween().tween_property(fade_overlay, "color:a", 0.0, 1.8)
