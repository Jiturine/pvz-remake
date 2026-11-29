class_name PoleVaultingZombieStatusComponent extends ZombieStatusComponent
## 撑杆僵尸特殊的状态组件，跳跃期间拒绝冻结、黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var movement_comp := Component.require_comp(get_parent(), PoleVaultingZombieMovementComponent) as PoleVaultingZombieMovementComponent
		if movement_comp.phase == PoleVaultingZombieMovementComponent.Phase.InVault:
			return false
	return super.can_apply_status(status_id)
