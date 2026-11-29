class_name BungeeZombieStatusComponent extends ZombieStatusComponent
## 仅在落地等待阶段接受寒冷、冻结和黄油。

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:chilled", &"vanilla:frozen", &"vanilla:buttered"]:
		var gameplay_comp := Component.require_comp(get_parent(), BungeeZombieComponent) as BungeeZombieComponent
		if gameplay_comp.phase != BungeeZombieComponent.Phase.Wait:
			return false
	return super.can_apply_status(status_id)
