class_name SpikerockAttackComponent extends AttackComponent
## 地刺王检测敌人并进行攻击的组件，每轮按动画轨道结算两次伤害。

var attack_box := BoxRange3D.from_center_half_extents(
	Vector3(-5.0 / 80.0, 0.0, 0.15),
	Vector3(15.0 / 80.0, 0.15, 0.2),
)

const ATTACK_CYCLE_TIME := 1.0

const VEHICLE_DAMAGE := 1800

var attacking := false
var attack_elapsed := 0.0
var hit_count := 0

var _query_shape := BoxShape3D.new()
var _gizmo_id := -1


func _ready() -> void:
	_query_shape.size = attack_box.bounds.size
	(get_parent() as Spikerock).attack_animation_trigger.connect(_on_attack_animation_trigger)


func _process(delta: float) -> void:
	var spikerock := get_parent() as Spikerock
	if not enabled or not spikerock.placed:
		return
	if not attacking:
		if not _query_targets().is_empty():
			_start_attack()
		return

	attack_elapsed += delta
	if attack_elapsed >= ATTACK_CYCLE_TIME:
		attacking = false
		attack_elapsed = 0.0
		hit_count = 0

func save() -> Dictionary:
	var data := super.save()
	data["attacking"] = attacking
	data["attack_elapsed"] = attack_elapsed
	data["hit_count"] = hit_count
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	attacking = data.get("attacking", false)
	attack_elapsed = data.get("attack_elapsed", 0.0)
	hit_count = data.get("hit_count", 0)

func enter_context(_context: Node) -> void:
	if _gizmo_id != -1:
		return
	_gizmo_id = Global.gizmo_manager.add_box(
		self,
		func() -> Vector3:
			var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
			return attack_box.to_world(position_comp.position_3d).get_center(),
		func() -> Vector3: return attack_box.get_half_extents(),
		Color(0.75, 0.2, 0.9),
		&"attack",
	)

func exit_context() -> void:
	if _gizmo_id != -1:
		Global.gizmo_manager.remove(_gizmo_id)
		_gizmo_id = -1

func _can_damage(target: Character, spikerock: Spikerock) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == spikerock.faction:
		return false
	if target.has_tag(&"untargetable"):
		return false
	if target.has_tag(&"airborne"):
		return false
	if target.has_tag(&"off_ground"):
		return false
	var candidate_position_comp := Component.get_comp(target, Position3DComponent) as Position3DComponent
	var candidate_board := target.context as Board
	if candidate_position_comp != null and candidate_board != null \
			and candidate_position_comp.position_3d.x > candidate_board.get_grid_right_boundary():
		return false
	for tag in [&"underground", &"tangle_kelp_target"]:
		if target.has_tag(tag):
			return false
	return true

func _start_attack() -> void:
	attacking = true
	attack_elapsed = 0.0
	hit_count = 0
	(get_parent() as Spikerock).play_attack_animation()

# 动画方法轨道决定伤害帧，避免逻辑计时与动画变速后发生偏离。
func _on_attack_animation_trigger() -> void:
	if not enabled or not attacking or hit_count >= 2:
		return
	hit_count += 1
	_damage_targets()

func _damage_targets() -> void:
	var spikerock := get_parent() as Spikerock
	for target in _query_targets():
		var damage := attack_damage
		if target.has_tag(&"spike_vulnerable_vehicle"):
			damage = VEHICLE_DAMAGE
		var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
		Global.audio_manager.play_sfx(&"splat")
		health_comp.take_damage(damage, {
			"source": spikerock,
			"damage_type": &"spike",
			"armor_mode": &"bypass_front_shield",
		})
		if target.has_tag(&"spike_vulnerable_vehicle"):
			(Component.require_comp(spikerock, HealthComponent) as HealthComponent).squish(target)

func _query_targets() -> Array[Character]:
	var board := (get_parent() as Entity).context as Board
	var spikerock := get_parent() as Spikerock
	var position_comp := Component.require_comp(spikerock, Position3DComponent) as Position3DComponent
	var result: Array[Character] = []
	for geometry_comp in board.intersect(_query_shape, attack_box.to_world(position_comp.position_3d).get_center()):
		var target := geometry_comp.get_parent() as Character
		if not _can_damage(target, spikerock) or result.has(target):
			continue
		result.append(target)
	return result
