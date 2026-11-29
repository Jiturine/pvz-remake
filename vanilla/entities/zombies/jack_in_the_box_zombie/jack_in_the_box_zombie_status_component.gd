class_name JackInTheBoxZombieStatusComponent extends ZombieStatusComponent
## 小丑僵尸的特殊状态组件,开盒阶段拒绝冻结、黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:frozen", &"vanilla:buttered"]:
		var gameplay_comp := Component.require_comp(get_parent(), JackInTheBoxZombieComponent) as JackInTheBoxZombieComponent
		if gameplay_comp.popping:
			return false
	return super.can_apply_status(status_id)
