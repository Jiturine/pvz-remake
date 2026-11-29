class_name BobsledZombieStatusComponent extends ZombieStatusComponent
## 小队仍与雪橇关联时（包括损坏退场）拒绝寒冷、冻结和黄油

func can_apply_status(status_id: StringName) -> bool:
	if status_id in [&"vanilla:chilled", &"vanilla:frozen", &"vanilla:buttered"]:
		var movement_comp := Component.require_comp(get_parent(), BobsledZombieMovementComponent) as BobsledZombieMovementComponent
		if movement_comp.riding:
			return false
	return super.can_apply_status(status_id)
