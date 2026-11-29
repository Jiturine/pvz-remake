class_name DiggerZombieStatusComponent extends ZombieStatusComponent
## 矿工僵尸的特殊状态组件，地下、出土和失去镐后的停顿期间拒绝寒冷、冻结、黄油状态

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:chilled", &"vanilla:frozen", &"vanilla:buttered"]:
		var zombie := get_parent() as DiggerZombie
		var movement_comp := Component.require_comp(zombie, DiggerZombieMovementComponent) as DiggerZombieMovementComponent
		if zombie.animation_state in [DiggerZombie.AnimationState.Dig, DiggerZombie.AnimationState.Drill, DiggerZombie.AnimationState.Landing] \
				or movement_comp.axe_pause_left > 0.0:
			return false
	return super.can_apply_status(status_id)
