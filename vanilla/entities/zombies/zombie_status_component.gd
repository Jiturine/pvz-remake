class_name ZombieStatusComponent extends StatusComponent
## 僵尸的状态组件基类

func can_apply_status(status_id: StringName) -> bool:
	if status_id not in [&"vanilla:chilled", &"vanilla:frozen", &"vanilla:buttered"]:
		return true
	var zombie := get_parent() as Zombie
	if not GameplayQuery.is_alive(zombie) or zombie.faction != Character.Faction.Zombie:
		return false
	if status_id == &"vanilla:buttered" and (zombie.has_tag(&"headless") or zombie.has_tag(&"tangle_kelp_target")):
		return false
	var rising_comp := Component.get_comp(zombie, GraveRisingComponent) as GraveRisingComponent
	if rising_comp and rising_comp.initialized and rising_comp.elapsed < rising_comp.duration:
		return false
	return true
