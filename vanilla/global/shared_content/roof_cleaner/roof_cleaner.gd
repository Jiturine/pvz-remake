class_name RoofCleaner extends Entity
## 屋顶清洁车

## 移动速度（格/秒）
const BASE_SPEED := 4.1625

## 碾压时的最低速度（格/秒）
const CHOMP_SPEED := 1.25

## 首次启动时从最低速度恢复的时长（秒）
const FIRST_CHOMP_DURATION := 0.25

## 碾压僵尸时先减速再恢复的总时长（秒）
const CHOMP_DURATION := 0.5

## 小推车与角色共用按行深度，并位于本行角色的前景侧
const ROW_RENDER_OFFSET := int(Position3DComponent.DEPTH_LAYER_STRIDE / 2.0)

## 触发检测盒
var trigger_box := BoxRange3D.from_axis_ranges(
	-0.35, 0.35,
	-0.15, 0.15,
	0.0, 0.5
)

## 碾压检测盒
var crush_box := BoxRange3D.from_axis_ranges(
	-0.35, 0.35,
	-0.15, 0.15,
	0.0, 0.5
)

const TRIGGER_GIZMO_COLOR := Color(0.15, 0.85, 1.0)
const CRUSH_GIZMO_COLOR := Color(1.0, 0.2, 0.1)

## 是否已经被僵尸触发
var activated: bool = false

## 碾压减速效果的剩余时间（秒）
var chomp_time_left: float = 0.0

var _trigger_shape: BoxShape3D
var _crush_shape: BoxShape3D
var _trigger_gizmo_id := -1
var _crush_gizmo_id := -1

@export var animation_tree: AnimationTree

func save() -> Dictionary:
	var data := super.save()
	data["activated"] = activated
	data["chomp_time_left"] = chomp_time_left
	data["animation_time"] = animation_tree.get("parameters/Run/current_position")
	return data

func restore(data: Dictionary):
	super.restore(data)
	activated = data.get("activated", false)
	chomp_time_left = data.get("chomp_time_left", 0.0)
	add_post_restore(func(_context: RestoreContext) -> void:
		animation_tree.active = true
		animation_tree.set("parameters/TimeSeek/seek_request", data.get("animation_time", 0.0))
		animation_tree.advance(0.0)
		animation_tree.active = activated
	)

func _ready():
	animation_tree.active = true
	animation_tree.advance(0.0)
	animation_tree.active = activated
	_trigger_shape = BoxShape3D.new()
	_trigger_shape.size = trigger_box.bounds.size
	_crush_shape = BoxShape3D.new()
	_crush_shape.size = crush_box.bounds.size

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	super.enter_context(board)
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	z_as_relative = false
	z_index = floori(position_comp.position_3d.y) * Position3DComponent.DEPTH_LAYER_STRIDE \
		+ ROW_RENDER_OFFSET
	if _trigger_gizmo_id != -1:
		return
	_trigger_gizmo_id = Global.gizmo_manager.add_box(
		self,
		func() -> Vector3: return _get_gizmo_center(trigger_box),
		func() -> Vector3: return trigger_box.get_half_extents(),
		TRIGGER_GIZMO_COLOR,
		&"attack",
	)
	_crush_gizmo_id = Global.gizmo_manager.add_box(
		self,
		func() -> Vector3: return _get_gizmo_center(crush_box),
		func() -> Vector3: return crush_box.get_half_extents(),
		CRUSH_GIZMO_COLOR,
		&"attack",
	)

func exit_context() -> void:
	if _trigger_gizmo_id != -1:
		Global.gizmo_manager.remove(_trigger_gizmo_id)
		_trigger_gizmo_id = -1
	if _crush_gizmo_id != -1:
		Global.gizmo_manager.remove(_crush_gizmo_id)
		_crush_gizmo_id = -1
	super.exit_context()

func _get_gizmo_center(box: BoxRange3D) -> Vector3:
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	return box.to_world(position_comp.position_3d).get_center()

func activate():
	if activated:
		return
	activated = true
	animation_tree.active = true
	animation_tree.advance(0.0)
	chomp_time_left = FIRST_CHOMP_DURATION
	Global.audio_manager.play_sfx(&"lawnmower")
	if context is Board:
		(context as Board).notify_lawn_mower_activated(self)

func _physics_process(delta: float):
	var board := self.context as Board
	var pos_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent

	var just_activated := false
	if not activated:
		var triggering_zombies := _detect_zombies(pos_comp, _trigger_shape, trigger_box)
		if triggering_zombies.is_empty():
			return
		activate()
		just_activated = true
		for zombie in triggering_zombies:
			_crush(zombie)

	if not just_activated:
		for zombie in _detect_zombies(pos_comp, _crush_shape, crush_box):
			if _crush(zombie):
				chomp_time_left = CHOMP_DURATION

	chomp_time_left = maxf(chomp_time_left - delta, 0.0)
	pos_comp.position_3d.x += _get_move_speed() * delta
	pos_comp.snap_to_ground()

	if pos_comp.position_3d.x > board.get_grid_right_boundary() + 1.0:
		queue_free()

func _detect_zombies(pos_comp: Position3DComponent, shape: BoxShape3D, box: BoxRange3D) -> Array:
	var board := self.context as Board
	var zombies: Dictionary = {}
	for geo_comp in board.intersect(shape, box.to_world(pos_comp.position_3d).get_center()):
		var parent := geo_comp.get_parent()
		if parent is Zombie and _can_mow(parent as Zombie, activated):
			zombies[parent.get_instance_id()] = parent
	return zombies.values()

func _get_move_speed() -> float:
	if chomp_time_left <= 0.0:
		return BASE_SPEED
	var progress := 1.0 - chomp_time_left / CHOMP_DURATION
	var recovery := 2.0 * progress - 1.0
	return lerpf(CHOMP_SPEED, BASE_SPEED, recovery * recovery)

func _crush(zombie: Zombie) -> bool:
	if not _can_mow(zombie, true):
		return false
	var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
	if health_comp.has_method(&"be_mowed"):
		if not GameplayQuery.is_alive(zombie):
			return false
		Global.audio_manager.play_sfx(&"splat")
		health_comp.call(&"be_mowed")
		return true
	return false

func _can_mow(zombie: Zombie, running: bool) -> bool:
	if zombie is BalloonZombie and zombie.has_tag(&"airborne"):
		return false
	if zombie.faction != Character.Faction.Zombie or not GameplayQuery.is_alive(zombie) or zombie is Zomboss:
		return false
	if zombie.has_tag(&"untargetable") or zombie.has_tag(&"tangle_kelp_target"):
		return false
	return running or (not zombie is BungeeZombie and not zombie.has_tag(&"headless"))
