class_name FootballHelmetArmorComponent extends ZombieArmorComponent
## 橄榄球头盔防具组件

func _ready() -> void:
	super._ready()
	(get_parent() as FootballZombie).mowed_animation_end.connect(_on_mowed_animation_end)

func initialize(data: Dictionary) -> void:
	max_armor_health = 1400
	super.initialize(data)

func _spawn_drop_item() -> void:
	var zombie := get_parent() as FootballZombie
	(Component.require_comp(zombie, ZombieDropComponent) as ZombieDropComponent).spawn_item( &"zombie_football_helmet", zombie.helmet_drop_marker, {
		"duration": 0.5,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(100.0, 140.0))) * 2.5,
		"rotation_speed": -randf_range(200.0, 400.0),
		"collision_spin": -randf_range(3.0, 6.0),
		"fade_start_ratio": 0.8,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.3),
		"ground_collision": true,
	}, {"vanilla:drop_kind": &"armor", "vanilla:armor_type": &"helmet"})

func _apply_visual_state() -> void:
	var zombie := get_parent() as FootballZombie
	zombie.helmet_node.visible = current_armor_health > 0
	zombie.hair_node.visible = current_armor_health <= 0
	if current_armor_health <= 0:
		return
	if current_armor_health < int(max_armor_health / 3.0):
		zombie.helmet_node.texture = zombie.helmet_texture_3
	elif current_armor_health < int(max_armor_health * 2.0 / 3.0):
		zombie.helmet_node.texture = zombie.helmet_texture_2

func _on_mowed_animation_end() -> void:
	remove_armor()
