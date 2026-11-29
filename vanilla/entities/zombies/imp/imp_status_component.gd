class_name ImpStatusComponent extends ZombieStatusComponent
## 小鬼僵尸的特殊状态组件，被投掷和落地阶段拒绝冻结、黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var zombie := get_parent() as Imp
		if zombie.animation_state in [Imp.AnimationState.Thrown, Imp.AnimationState.Land]:
			return false
	return super.can_apply_status(status_id)
