class_name ScreenDoorZombieDropComponent extends NormalZombieDropComponent
## 铁门存在时保留手臂；掉盾后沿用普通僵尸的断肢参数和事件。

func drop_arm(parameters: Dictionary = {}) -> void:
	var shield := Component.require_comp(get_parent(), ScreenDoorShieldComponent) as ScreenDoorShieldComponent
	if shield.current_armor_health > 0:
		return
	super.drop_arm(parameters)
