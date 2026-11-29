class_name DiggerHelmetArmorComponent extends ZombieArmorComponent
## 矿工安全帽防具组件

func initialize(data: Dictionary) -> void:
	max_armor_health = 100
	super.initialize(data)

func _apply_visual_state() -> void:
	var zombie := get_parent() as DiggerZombie
	zombie.helmet_node.visible = current_armor_health > 0
	if current_armor_health <= 0:
		return
	if current_armor_health < int(max_armor_health / 3.0):
		zombie.helmet_node.texture = zombie.helmet_damaged_2_texture
	elif current_armor_health < int(max_armor_health * 2.0 / 3.0):
		zombie.helmet_node.texture = zombie.helmet_damaged_1_texture
	else:
		zombie.helmet_node.texture = zombie.helmet_texture

func _spawn_drop_item() -> void:
	var zombie := get_parent() as DiggerZombie
	(Component.require_comp(zombie, ZombieDropComponent) as ZombieDropComponent).spawn_item( &"zombie_headlight", zombie.helmet_drop_marker, {
		"duration": 0.5,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(180.0, 240.0))) * 2.5,
		"rotation_speed": randf_range(200.0, 400.0),
		"collision_spin": randf_range(3.0, 6.0),
		"fade_start_ratio": 0.8,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.3),
	}, {"vanilla:drop_kind": &"armor", "vanilla:armor_type": &"helmet"})
