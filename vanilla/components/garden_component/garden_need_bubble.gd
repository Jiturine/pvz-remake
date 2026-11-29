class_name GardenNeedBubble extends Node2D
## 花园植物显示需求资源的气泡

## 需要肥料，杀虫剂，录音机的图标
@export var need_icon: Sprite2D

## 需要水的图标
@export var water_icon: Sprite2D

func show_need(water: bool, icon_frame: int = -1) -> void:
	visible = water or icon_frame >= 0
	water_icon.visible = water
	need_icon.visible = icon_frame >= 0
	if icon_frame >= 0:
		need_icon.frame = icon_frame
