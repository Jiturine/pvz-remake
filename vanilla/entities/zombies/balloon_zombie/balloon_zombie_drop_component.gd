class_name BalloonZombieDropComponent extends ZombieDropComponent
## BalloonZombie 的专属部件掉落。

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
		var zombie := get_parent() as BalloonZombie
		if has_dropped_arm:
			zombie.hide_outer_arm()
		if has_dropped_head:
			zombie.add_tag(&"headless")
			zombie.hide_head()
	)


func drop_arm(parameters: Dictionary = {}) -> void:
	if has_dropped_arm:
		return
	has_dropped_arm = true
	var zombie := get_parent() as BalloonZombie
	zombie.hide_outer_arm()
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
	var drop_item := spawn_limb(&"balloon_zombie_arm", zombie.arm_drop_marker, data, {"vanilla:drop_kind": &"arm"})
	arm_dropped.emit(drop_item)

func drop_head(parameters: Dictionary = {}) -> void:
	if has_dropped_head:
		return
	has_dropped_head = true
	var zombie := get_parent() as BalloonZombie
	spawn_item(&"balloon_zombie_hat", zombie.hat_drop_marker, {
		"duration": 1.8,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(150.0, 170.0))) * 6.25,
		"rotation_speed": randf_range(-1720.0, 1720.0),
		"collision_spin": -randf_range(300.0, 350.0),
		"fade_start_ratio": 0.95,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.0),
		"bounce_fade": Vector2(0.4, 0.5),
	}, {"vanilla:drop_kind": &"hat"})
	spawn_item(&"balloon_zombie_propeller", zombie.propeller_drop_marker, {
		"duration": 1.8,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(150.0, 170.0))) * 6.25,
		"rotation_speed": randf_range(-5720.0, 5720.0),
		"collision_spin": -randf_range(300.0, 350.0),
		"fade_start_ratio": 0.95,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.0),
		"bounce_fade": Vector2(0.4, 0.5),
	}, {"vanilla:drop_kind": &"propeller"})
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
	var drop_item := spawn_limb(&"balloon_zombie_head", zombie.head_drop_marker, data, {"vanilla:drop_kind": &"head"})
	head_dropped.emit(drop_item)
