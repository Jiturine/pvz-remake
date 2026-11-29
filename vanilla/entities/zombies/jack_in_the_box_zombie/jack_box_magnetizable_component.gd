class_name JackBoxMagnetizableComponent extends MagnetizableComponent
## 玩偶盒只在尚未开始开盒时可以吸走。

func can_be_magnetized() -> bool:
	var box := Component.require_comp(get_parent(), JackInTheBoxZombieComponent) as JackInTheBoxZombieComponent
	return enabled and box.has_box and not box.popping

func extract_for_magnet() -> Dictionary:
	var zombie := get_parent() as JackInTheBoxZombie
	var source := zombie.box_sprite
	var snapshot := {
		"texture": source.texture,
		"global_transform": source.global_transform,
		"z_index": get_sprite_z_index(source),
		"centered": source.centered,
		"offset": source.offset,
		"hframes": source.hframes,
		"vframes": source.vframes,
		"frame": source.frame,
		"flip_h": source.flip_h,
		"flip_v": source.flip_v,
	}
	(Component.require_comp(zombie, JackInTheBoxZombieComponent) as JackInTheBoxZombieComponent).lose_box()
	return snapshot
