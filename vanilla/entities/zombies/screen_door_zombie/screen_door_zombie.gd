class_name ScreenDoorZombie extends NormalZombieBase
## 铁门僵尸

# 铁门完整与两档破损贴图
@export var screen_door_texture_1: Texture2D

@export var screen_door_texture_2: Texture2D

@export var screen_door_texture_3: Texture2D

## 铁门贴图节点。
@export var screen_door_node: Sprite2D

## 铁门独立渲染层，用于盾牌受击高亮。
@export var shield_effect_layer: EffectLayer

## 不持盾或啃咬时显示的普通内侧手臂组。
@export var normal_inner_arm: Node2D

## 持盾行走时显示的内侧手臂。
@export var door_inner_arm: Sprite2D

## 持盾行走时显示的内侧手掌。
@export var door_inner_hand: Sprite2D

## 持盾行走时显示的外侧手臂。
@export var door_outer_arm: Sprite2D


func hide_outer_arm() -> void:
	super.hide_outer_arm()
	door_outer_arm.hide()
