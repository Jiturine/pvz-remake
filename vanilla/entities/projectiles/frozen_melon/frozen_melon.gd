class_name FrozenMelon extends Melon
## 冰瓜投射物，对直击及溅射目标施加寒冷状态

func _hit_target(direct_target: Character, health_comp: HealthComponent,
		origin: Vector3, direction: Vector3) -> void:
	var targets := _find_splash_targets(origin)
	if not targets.has(direct_target):
		targets.append(direct_target)
	super._hit_target(direct_target, health_comp, origin, direction)
	var application := {"source": self}
	for target in targets:
		var statuses_comp := Component.get_comp(target, StatusComponent) as StatusComponent
		if statuses_comp:
			statuses_comp.apply_status(&"vanilla:chilled", application)

func _splat_entity_id() -> StringName:
	return &"frozen_melon_impact"
