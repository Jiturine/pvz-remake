class_name ScreenDoorShieldComponent extends FrontShieldArmorComponent
## 铁门防具组件

func _ready() -> void:
	var zombie := get_parent() as ScreenDoorZombie
	zombie.mowed_animation_end.connect(_on_mowed_animation_end)
	zombie.attack_started.connect(_apply_visual_state)
	zombie.walk_started.connect(_apply_visual_state)
	zombie.death_started.connect(_on_death_started)
	super._ready()

func initialize(data: Dictionary) -> void:
	max_armor_health = 1100
	super.initialize(data)

func restore(data: Dictionary) -> void:
	super.restore(data)
	add_post_restore(func(_context: RestoreContext) -> void:
		_apply_visual_state()
	)

func _shield_effect_layer() -> EffectLayer:
	return (get_parent() as ScreenDoorZombie).shield_effect_layer

func _spawn_drop_item() -> void:
	var zombie := get_parent() as ScreenDoorZombie
	(Component.require_comp(zombie, ZombieDropComponent) as ZombieDropComponent).spawn_item( &"zombie_screen_door", zombie.shield_drop_marker, {
		"duration": 0.4,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(120.0, 180.0))) * 2.5,
		"rotation_speed": -randf_range(200.0, 400.0),
		"collision_spin": -randf_range(3.0, 6.0),
		"fade_start_ratio": 0.8,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.3),
		"ground_collision": true,
	}, {"vanilla:drop_kind": &"armor", "vanilla:armor_type": &"shield"})

# 持盾行走与啃咬使用不同手臂
func _apply_visual_state() -> void:
	var zombie := get_parent() as ScreenDoorZombie
	var carrying := current_armor_health > 0
	var use_door_arms := carrying and not zombie.is_attacking
	var has_arm := not (Component.require_comp(zombie, ScreenDoorZombieDropComponent) as ScreenDoorZombieDropComponent).has_dropped_arm

	zombie.screen_door_node.visible = carrying
	zombie.normal_inner_arm.visible = not use_door_arms
	zombie.outer_arm_upper_sprite.visible = not use_door_arms
	zombie.outer_arm_lower_group.visible = not use_door_arms and has_arm
	zombie.door_inner_arm.visible = use_door_arms
	zombie.door_inner_hand.visible = use_door_arms
	zombie.door_outer_arm.visible = use_door_arms and has_arm

	if not carrying:
		return
	if current_armor_health < int(max_armor_health / 3.0):
		zombie.screen_door_node.texture = zombie.screen_door_texture_3
	elif current_armor_health < int(max_armor_health * 2.0 / 3.0):
		zombie.screen_door_node.texture = zombie.screen_door_texture_2
	else:
		zombie.screen_door_node.texture = zombie.screen_door_texture_1

func _on_death_started() -> void:
	remove_armor()

func _on_mowed_animation_end() -> void:
	remove_armor()
