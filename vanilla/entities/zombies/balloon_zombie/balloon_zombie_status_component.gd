class_name BalloonZombieStatusComponent extends ZombieStatusComponent
## 气球僵尸特殊状态组件，飞行与爆球阶段拒绝冻结、黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var zombie := get_parent() as BalloonZombie
		if zombie.animation_state in [BalloonZombie.AnimationState.Idle, BalloonZombie.AnimationState.Pop]:
			return false
	return super.can_apply_status(status_id)
