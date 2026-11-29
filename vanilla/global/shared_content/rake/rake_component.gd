class_name RakeComponent extends Component
## 钉耙的检测、单次伤害与退场计时的功能组件

enum Phase {
	Attracting,
	Waiting,
	Triggered,
	Spent,
}

var trigger_box := BoxRange3D.from_axis_ranges(
	-0.5, 0.2875, 
	-0.3, 0.3, 
	0.0, 1.0
)

var phase := Phase.Attracting
var time_left := 0.0
var _gizmo_id := -1
var _shape: BoxShape3D


func _ready() -> void:
	_shape = BoxShape3D.new()
	_shape.size = trigger_box.bounds.size
	(get_parent() as Rake).impact.connect(_on_impact)

func _physics_process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	if not enabled or board == null or not Global.game.is_battle_running(board):
		return
	if phase in [Phase.Attracting, Phase.Waiting]:
		if _find_zombie() != null:
			phase = Phase.Triggered
			time_left = 2.0
			(get_parent() as Rake).play_trigger()
			Global.audio_manager.play_sfx(&"rake_swing")
	else:
		time_left = maxf(time_left - delta, 0.0)
		if time_left <= 0.0:
			get_parent().queue_free()

func save() -> Dictionary:
	return {
		"phase": phase, 
		"time_left": time_left
	}

func restore(data: Dictionary) -> void:
	phase = data["phase"]
	time_left = data["time_left"]

func enter_context(_context: Node) -> void:
	_gizmo_id = Global.gizmo_manager.add_box(self, _box_center,
		func() -> Vector3: return trigger_box.get_half_extents(),
		Color(1.0, 0.65, 0.1), &"attack")

func exit_context() -> void:
	if _gizmo_id != -1:
		Global.gizmo_manager.remove(_gizmo_id)
		_gizmo_id = -1

func _box_center() -> Vector3:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	return trigger_box.to_world(position_comp.position_3d).get_center()

func _find_zombie() -> Zombie:
	var board := (get_parent() as Entity).context as Board
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var row := board.get_nearest_row(position_comp.position_3d)
	var best: Zombie
	for geometry_comp in board.intersect(_shape, _box_center()):
		var zombie := geometry_comp.get_parent() as Zombie
		if zombie == null or not _is_valid_attack_candidate(zombie, Character.Faction.Plant) \
				or GameplayQuery.is_dying(zombie):
			continue
		var zombie_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
		if board.get_nearest_row(zombie_position_comp.position_3d) != row:
			continue
		var sled_comp := Component.get_comp(zombie, BobsledZombieMovementComponent) as BobsledZombieMovementComponent
		if sled_comp != null and sled_comp.riding:
			continue
		# 物理查询不保证顺序，保留原先按场景节点顺序选中第一只的规则。
		if best == null or zombie.get_index() < best.get_index():
			best = zombie
	return best

func _on_impact() -> void:
	var board := (get_parent() as Entity).context as Board
	if not enabled or phase != Phase.Triggered or board == null \
			or not Global.game.is_battle_running(board):
		return
	phase = Phase.Spent
	var zombie := _find_zombie()
	if zombie != null:
		(Component.require_comp(zombie, HealthComponent) as HealthComponent).take_damage(1800, {})
		Global.audio_manager.play_sfx(&"bonk")

func _is_valid_attack_candidate(target: Character, faction: Character.Faction) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var candidate_health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
	if candidate_health_comp == null or not candidate_health_comp.is_alive() or target.faction == faction:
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
	return true
