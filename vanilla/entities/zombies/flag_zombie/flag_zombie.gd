class_name FlagZombie extends NormalZombieBase
## 旗帜僵尸

## 跟随旗手手臂移动的旗杆与旗帜。
@export var flag_pole: ZombieFlagPole

## 旗帜掉落物的生成位置与朝向。
@export var flag_drop_marker: Marker2D

## 持旗姿势由旗手和共用的纱门内侧手臂组成。
@export var flag_hand: Sprite2D
@export var flag_arm: Sprite2D
@export var normal_inner_arm: Node2D

var has_dropped_flag := false

func save() -> Dictionary:
	var data := super.save()
	data["flag"] = flag_pole.save()
	data["has_dropped_flag"] = has_dropped_flag
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	flag_pole.restore(data["flag"])
	if data.get("has_dropped_flag", false):
		hide_flag_hand()

func hide_flag_hand() -> void:
	has_dropped_flag = true
	flag_pole.hide()
	flag_hand.hide()
	flag_arm.hide()
	normal_inner_arm.show()
