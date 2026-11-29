class_name FlagZombieDropComponent extends ZombieDropComponent
## FlagZombie 的专属部件掉落。

signal arm_dropped(drop_item: ZombieDropItem)
signal head_dropped(drop_item: ZombieDropItem)

var has_dropped_arm := false
var has_dropped_head := false

func save() -> Dictionary:
	return {"has_dropped_arm": has_dropped_arm, "has_dropped_head": has_dropped_head}

func restore(data: Dictionary) -> void:
	has_dropped_arm = data["has_dropped_arm"]
	has_dropped_head = data["has_dropped_head"]
	add_post_restore(func(_context: RestoreContext) -> void:
		var zombie := get_parent() as FlagZombie
		if has_dropped_arm:
			zombie.hide_outer_arm()
			zombie.flag_pole.set_broken_texture()
		if has_dropped_head or (Component.require_comp(zombie, HealthComponent) as HealthComponent).current_health <= 0:
			zombie.hide_flag_hand()
		if has_dropped_head:
			zombie.add_tag(&"headless")
			zombie.hide_head()
	)


func drop_arm(parameters: Dictionary = {}) -> void:
	if has_dropped_arm:
		return
	has_dropped_arm = true
	var zombie := get_parent() as FlagZombie
	zombie.hide_outer_arm()
	zombie.flag_pole.set_broken_texture()
	var data := {
		"duration": 0.6,
		"gravity": 1500.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(90.0, 185.0))) * 0.5,
		"rotation_speed": randf_range(0.0, 360.0),
		"collision_spin": randf_range(3.0, 6.0),
		"fade_start_ratio": 0.9,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.5, 0.5),
	}
	data.merge(parameters, true)
	var drop_item := spawn_limb(&"normal_zombie_arm", zombie.arm_drop_marker, data, {"vanilla:drop_kind": &"arm"})
	arm_dropped.emit(drop_item)

func drop_head(parameters: Dictionary = {}) -> void:
	if has_dropped_head:
		return
	has_dropped_head = true
	var zombie := get_parent() as FlagZombie
	zombie.add_tag(&"headless")
	var statuses_comp := Component.get_comp(zombie, StatusComponent) as StatusComponent
	if statuses_comp:
		statuses_comp.remove_status(&"vanilla:buttered")
	zombie.hide_head()
	var data := {
		"duration": 1.8,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(150.0, 185.0))) * 4.125,
		"rotation_speed": randf_range(-720.0, 720.0),
		"collision_spin": -randf_range(3.0, 6.0),
		"fade_start_ratio": 0.95,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.0),
		"bounce_fade": Vector2(0.4, 0.5),
	}
	data.merge(parameters, true)
	var drop_item := spawn_limb(&"normal_zombie_head", zombie.head_drop_marker, data, {"vanilla:drop_kind": &"head"})
	drop_flag()
	head_dropped.emit(drop_item)

func drop_flag() -> void:
	var zombie := get_parent() as FlagZombie
	if zombie.has_dropped_flag:
		return
	spawn_item(&"zombie_flag", zombie.flag_drop_marker, {
		"duration": 0.5,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(120.0, 160.0))) * 2.5,
		"rotation_speed": -randf_range(200.0, 600.0),
		"collision_spin": -randf_range(3.0, 6.0),
		"constant_velocity_3d": Vector3(100.0 / 80.0, 0.0, 0.0),
		"fade_start_ratio": 0.8,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.3),
	}, {"vanilla:drop_kind": &"flag"})
	zombie.hide_flag_hand()
