class_name ZomboniStatusComponent extends ZombieStatusComponent
## 冰车僵尸的特殊状态组件，拒绝寒冷、冻结、黄油。

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:chilled", &"vanilla:frozen", &"vanilla:buttered"]:
		return false
	return super.can_apply_status(status_id)
