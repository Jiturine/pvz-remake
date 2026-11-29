class_name DancerDropComponent extends ZombieDropComponent
## Zombie 的专属部件掉落。

signal arm_dropped(drop_item: ZombieDropItem)
signal head_dropped(drop_item: ZombieDropItem)

var has_dropped_arm := false
var has_dropped_head := false
var arm_drop_id: StringName = &"dancing_zombie_arm"
var head_drop_id: StringName = &"dancing_zombie_head"

func initialize(data: Dictionary) -> void:
	arm_drop_id = data.get("arm_drop_id", arm_drop_id)
	head_drop_id = data.get("head_drop_id", head_drop_id)

func save() -> Dictionary:
	return {"has_dropped_arm": has_dropped_arm, "has_dropped_head": has_dropped_head,
		"arm_drop_id": arm_drop_id, "head_drop_id": head_drop_id}

func restore(data: Dictionary) -> void:
	has_dropped_arm = data["has_dropped_arm"]
	has_dropped_head = data["has_dropped_head"]
	arm_drop_id = data["arm_drop_id"]
	head_drop_id = data["head_drop_id"]
	add_post_restore(func(_context: RestoreContext) -> void:
		var zombie := get_parent() as Zombie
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
	var zombie := get_parent() as Zombie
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
	var drop_item := spawn_limb(arm_drop_id, zombie.arm_drop_marker, data, {"vanilla:drop_kind": &"arm"})
	arm_dropped.emit(drop_item)

func drop_head(parameters: Dictionary = {}) -> void:
	if has_dropped_head:
		return
	has_dropped_head = true
	var zombie := get_parent() as Zombie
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
	var drop_item := spawn_limb(head_drop_id, zombie.head_drop_marker, data, {"vanilla:drop_kind": &"head"})
	head_dropped.emit(drop_item)
