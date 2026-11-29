class_name AchievementItem extends Control
## 成就页面的一个成就项

## 成就缩略图
@export var icon: TextureRect

## 成就标题
@export var title: Label

## 成就描述
@export var description: Label

func initialize(achievement: Achievement, unlocked: bool) -> void:
	icon.texture = achievement.thumbnail
	icon.modulate.a = 1.0 if unlocked else 32.0 / 255.0
	title.text = achievement.title
	description.text = achievement.description
	custom_minimum_size.y = maxf(57.0, 20.0 + description.get_minimum_size().y)
