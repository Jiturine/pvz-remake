class_name AdventureRegularReward extends AdventureRewardScene
## 显示植物卡牌和普通道具奖励。

## 奖励标题。
@export var title_label: Label

## 奖励名称。
@export var reward_name_label: Label

## 奖励简介。
@export var description_label: Label

## 所有奖励的几何中心，子节点围绕锚点原点摆放。
@export var reward_anchor: Control

## 普通道具的主体图片。
@export var detail_image: TextureRect

## 奖励页背景。
@export var background: TextureRect

## 入场时覆盖画面的白色遮罩。
@export var fade_overlay: ColorRect

## 继续按钮
@export var continue_button: Button

## 主菜单按钮
@export var menu_button: Button

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"tap")
	if reward == null:
		push_error("AdventureRegularReward: 缺少奖励定义。")
		return
	if reward is ZombieNoteRewardDefinition:
		push_error("AdventureRegularReward: 僵尸便签应使用专用场景。")
		return
	Global.game.main_music_playback.select_bgm(&"zen_garden")
	if reward.background_texture:
		background.texture = reward.background_texture
	title_label.text = reward.title
	reward_name_label.text = reward.display_name
	description_label.text = reward.description
	continue_button.text = reward.continue_text
	if reward is PlantCardRewardDefinition:
		_show_plant_reward(reward as PlantCardRewardDefinition)
	elif reward is ItemRewardDefinition:
		_show_item_reward(reward as ItemRewardDefinition)
	fade_overlay.show()
	create_tween().tween_property(fade_overlay, "color:a", 0.0, 1.8)


func _show_plant_reward(plant_reward: PlantCardRewardDefinition) -> void:
	var card := Global.game.card_manager.create_plant_card(
		plant_reward.card_id, &"classic",
	)
	if card == null:
		return
	reward_anchor.add_child(card)
	card.hide_tooltip()
	card.position = Vector2.ZERO
	card.scale = Vector2(2.0, 2.0)
	card.cost_node.show()
	card.cool_down_bar.hide()
	card.button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.background.size = card.background.size.max(card.background.get_combined_minimum_size())
	_center_reward(card, card.background)
	var cost_transform := card.cost_node.get_global_transform_with_canvas()
	card.cost_node.position += cost_transform.basis_xform_inv(
		cost_transform.origin.round() - cost_transform.origin)


func _show_item_reward(item_reward: ItemRewardDefinition) -> void:
	detail_image.texture = item_reward.detail_texture
	detail_image.size = item_reward.detail_texture.get_size()
	detail_image.scale = item_reward.detail_scale
	detail_image.show()
	_center_reward(detail_image, detail_image)


func _center_reward(view: Control, geometry: Control) -> void:
	var center := geometry.get_global_transform() * (geometry.size * 0.5)
	view.position -= reward_anchor.get_global_transform().affine_inverse() * center
