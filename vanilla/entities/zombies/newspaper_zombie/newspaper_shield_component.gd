class_name NewspaperShieldComponent extends FrontShieldArmorComponent
## 报纸防具组件

func _ready() -> void:
	get_parent().mowed_animation_end.connect(_on_mowed_animation_end)
	var zombie := get_parent() as NewspaperZombie
	zombie.death_started.connect(_drop_before_death)
	super._ready()

func initialize(data: Dictionary) -> void:
	max_armor_health = 150
	super.initialize(data)

func remove_armor(spawn_drop := true) -> void:
	if current_armor_health <= 0:
		return
	super.remove_armor(spawn_drop)
	(Component.require_comp(get_parent(), NewspaperZombieComponent) as NewspaperZombieComponent).begin_gasp()

func _shield_effect_layer() -> EffectLayer:
	return (get_parent() as NewspaperZombie).paper_effect_layer

func _drop_before_death() -> void:
	remove_armor()

## 原版对应防具粒子的发射、旋转、反弹与淡出参数。
func _spawn_drop_item() -> void:
	var zombie := get_parent() as NewspaperZombie
	(Component.require_comp(zombie, ZombieDropComponent) as ZombieDropComponent).spawn_item( &"zombie_newspaper", zombie.paper_drop_marker, {
		"duration": 0.4,
		"gravity": 1700.0 / 80.0,
		"velocity_3d": Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(randf_range(120.0, 180.0))) * 2.5,
		"rotation_speed": -randf_range(200.0, 400.0),
		"collision_spin": 0.0,
		"fade_start_ratio": 0.6,
		"spin_end_ratio": 0.4,
		"bounce": Vector2(0.3, 0.3),
		"ground_collision": false,
	}, {"vanilla:drop_kind": &"armor", "vanilla:armor_type": &"shield"})

func _apply_visual_state() -> void:
	var zombie := get_parent() as NewspaperZombie
	zombie.paper_node.visible = current_armor_health > 0
	if current_armor_health <= 0:
		return
	if current_armor_health < int(max_armor_health / 3.0):
		zombie.paper_node.texture = zombie.paper_texture_3
	elif current_armor_health < int(max_armor_health * 2.0 / 3.0):
		zombie.paper_node.texture = zombie.paper_texture_2
	else:
		zombie.paper_node.texture = zombie.paper_texture_1

func _on_mowed_animation_end() -> void:
	remove_armor()

func absorb_damage(damage: int, info: Dictionary) -> int:
	if current_armor_health > 0 and damage >= current_armor_health and info.get("corpse_mode", &"normal") != &"remove" and info.get("armor_mode", &"normal") != &"bypass_front_shield":
		Global.audio_manager.play_sfx(&"newspaper_rip")
	return super.absorb_damage(damage, info)
