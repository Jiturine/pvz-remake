class_name DolphinRiderZombieStatusComponent extends ZombieStatusComponent
## 海豚僵尸特有的状态组件，入水和跳跃阶段拒绝冻结、黄油。

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var movement_comp := Component.require_comp(get_parent(), DolphinRiderZombieMovementComponent) as DolphinRiderZombieMovementComponent
		if movement_comp.phase in [DolphinRiderZombieMovementComponent.Phase.EnteringPool, DolphinRiderZombieMovementComponent.Phase.Jumping]:
			return false
	return super.can_apply_status(status_id)
