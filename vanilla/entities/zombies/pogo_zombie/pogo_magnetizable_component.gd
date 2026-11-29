class_name PogoMagnetizableComponent extends MagnetizableComponent
## 将跳杆交给磁力菇，失杆后的移动由原移动组件接管。

func can_be_magnetized() -> bool:
	return enabled and (get_parent() as PogoZombie).has_pogo

func extract_for_magnet() -> Dictionary:
	var zombie := get_parent() as PogoZombie
	var source := zombie.pogo_magnet_sprite
	var drops := Component.require_comp(zombie, PogoZombieDropComponent) as PogoZombieDropComponent
	var snapshot := {
		"texture": source.texture,
		"global_transform": source.global_transform,
		"z_index": get_sprite_z_index(source),
		"centered": source.centered,
		"offset": source.offset,
		"hframes": source.hframes,
		"vframes": source.vframes,
		"frame": 2 if drops.has_dropped_arm else 0,
		"flip_h": source.flip_h,
		"flip_v": source.flip_v,
	}
	(Component.require_comp(zombie, PogoZombieMovementComponent) as PogoZombieMovementComponent).break_pogo()
	return snapshot
