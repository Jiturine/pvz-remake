class_name GameplayQuery extends RefCounted
## 查询角色的生命状态；具体攻击与交互规则由调用方决定。

static func is_alive(target: Character) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	return health_comp != null and health_comp.is_alive()

static func is_dying(target: Character) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	return health_comp != null and health_comp.is_alive() and health_comp.is_dying()
