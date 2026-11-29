class_name LadderShieldComponent extends FrontShieldArmorComponent
## 扶梯防具组件

func _ready() -> void:
	get_parent().mowed_animation_end.connect(_on_mowed_animation_end)
	var zombie := get_parent() as LadderZombie
	zombie.death_started.connect(_drop_before_death)
	super._ready()

func initialize(data: Dictionary) -> void:
	max_armor_health = 500
	super.initialize(data)

func remove_armor(spawn_drop := true) -> void:
	if current_armor_health <= 0:
		return
	super.remove_armor(spawn_drop)
	(Component.require_comp(get_parent(), LadderZombieComponent) as LadderZombieComponent).lose_ladder()

func _shield_effect_layer() -> EffectLayer:
	return (get_parent() as LadderZombie).ladder_effect_layer

func _drop_before_death() -> void:
	remove_armor(true)

func _spawn_drop_item() -> void:
	var zombie := get_parent() as LadderZombie
	(Component.require_comp(zombie, ZombieDropComponent) as ZombieDropComponent).spawn_item( &"zombie_ladder", zombie.ladder_drop_marker, {
		"duration": 0.4,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(100.0, 120.0))) * 2.5,
		"rotation_speed": -randf_range(400.0, 500.0),
		"collision_spin": -randf_range(3.0, 6.0),
		"fade_start_ratio": 0.6,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.3),
	}, {"vanilla:drop_kind": &"armor", "vanilla:armor_type": &"shield"})

func _apply_visual_state() -> void:
	var zombie := get_parent() as LadderZombie
	zombie.ladder_node.visible = true if current_armor_health > 0 else false
	if current_armor_health <= 0:
		return
	if current_armor_health < int(max_armor_health / 3.0):
		zombie.ladder_node.texture = zombie.ladder_damage_2
	elif current_armor_health < int(max_armor_health * 2.0 / 3.0):
		zombie.ladder_node.texture = zombie.ladder_damage_1
	else:
		zombie.ladder_node.texture = zombie.ladder_normal

func _on_mowed_animation_end() -> void:
	remove_armor(true)
