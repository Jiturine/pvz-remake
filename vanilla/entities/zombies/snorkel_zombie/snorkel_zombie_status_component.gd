class_name SnorkelZombieStatusComponent extends ZombieStatusComponent
## 潜水僵尸特殊的状态组件，入水阶段拒绝冻结、黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var movement_comp := Component.require_comp(get_parent(), SnorkelZombieMovementComponent) as SnorkelZombieMovementComponent
		if movement_comp.phase == SnorkelZombieMovementComponent.Phase.EnteringPool:
			return false
	return super.can_apply_status(status_id)
