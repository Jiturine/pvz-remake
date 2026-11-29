class_name PogoZombieStatusComponent extends ZombieStatusComponent
## 跳跳僵尸的特殊状态组件，持杆弹跳阶段拒绝冻结、黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var zombie := get_parent() as PogoZombie
		if zombie.has_pogo and zombie.animation_state == PogoZombie.AnimationState.Pogo:
			return false
	return super.can_apply_status(status_id)
