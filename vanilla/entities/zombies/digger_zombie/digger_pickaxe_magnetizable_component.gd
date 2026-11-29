class_name DiggerPickaxeMagnetizableComponent extends MagnetizableComponent
## 提供矿工十字镐的磁力吸取能力组件

var extracted := false

func save() -> Dictionary:
	return {"extracted": extracted}

func restore(data: Dictionary) -> void:
	extracted = data.get("extracted", false)
	(get_parent() as DiggerZombie).pickaxe_group.visible = not extracted

func can_be_magnetized() -> bool:
	return enabled and not extracted and (get_parent() as DiggerZombie).pickaxe_group.is_visible_in_tree()

func extract_for_magnet() -> Dictionary:
	var zombie := get_parent() as DiggerZombie
	var source := zombie.pickaxe_node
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
	extracted = true
	zombie.pickaxe_group.hide()
	(Component.require_comp(zombie, DiggerZombieMovementComponent) as DiggerZombieMovementComponent).lose_pickaxe()
	return snapshot
