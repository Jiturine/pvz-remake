class_name BobsledStatusComponent extends ZombieStatusComponent
## 载具阶段拒绝寒冷、冻结和黄油；独立于队员下车后的状态资格。

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:chilled", &"vanilla:frozen", &"vanilla:buttered"]:
		return false
	return super.can_apply_status(status_id)
