class_name PoolCleaner extends Entity
## 泳池清洁车

enum HeightState {
	Land,
	Descending,
	Water,
	Ascending,
}

## 移动速度（格/秒）
const BASE_SPEED := 3.125

## 碾压时的最低速度（格/秒）
const CHOMP_SPEED := 1.25

## 首次启动时从最低速度恢复的时长（秒）
const FIRST_CHOMP_DURATION := 0.25

## 碾压僵尸时先减速再恢复的总时长（秒）
const CHOMP_DURATION := 0.5

## 入水和出水时车体的纵向偏移
const WATER_TRANSITION_PIXELS := 28.0

## 入水和出水时车体的升降速度（像素/秒）
const WATER_TRANSITION_SPEED := 200.0

const ROW_RENDER_OFFSET := Position3DComponent.DEPTH_LAYER_STRIDE / 2

## 触发检测盒
var trigger_box := BoxRange3D.from_axis_ranges(
	-0.35, 0.35,
	-0.15, 0.15,
	0.0, 0.5
)
## 启动后吸入僵尸的检测盒
var crush_box := BoxRange3D.from_axis_ranges(
	-0.35, 0.35,
	-0.15, 0.15,
	0.0, 0.5
)

const TRIGGER_GIZMO_COLOR := Color(0.15, 0.85, 1.0)

const CRUSH_GIZMO_COLOR := Color(1.0, 0.2, 0.1)

@export var body: EffectLayer

## 裁切入水车体的位置
@export var water_clip_marker: Marker2D

@export var animation_tree: AnimationTree

## 是否已经被僵尸触发
var activated := false

var height_state := HeightState.Land

## 碾压减速效果的剩余时间（秒）
var chomp_time_left := 0.0

var _trigger_shape: BoxShape3D
var _crush_shape: BoxShape3D
var _trigger_gizmo_id := -1
var _crush_gizmo_id := -1


func _ready() -> void:
	_trigger_shape = BoxShape3D.new()
	_trigger_shape.size = trigger_box.bounds.size
	_crush_shape = BoxShape3D.new()
	_crush_shape.size = crush_box.bounds.size
	_play_animation(&"Land", false)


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

## 立即启动
func activate() -> void:
	if activated:
		return
	activated = true
	chomp_time_left = FIRST_CHOMP_DURATION
	Global.audio_manager.play_sfx(&"pool_cleaner")
	_play_base_animation()
	if context is Board:
		(context as Board).notify_lawn_mower_activated(self)

func _physics_process(delta: float) -> void:
	var board := self.context as Board
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	if board == null:
		return

	var just_activated := false
	if not activated:
		var triggering_zombies := _detect_zombies(position_comp, _trigger_shape, trigger_box)
		if triggering_zombies.is_empty():
			return
		activate()
		just_activated = true
		for zombie in triggering_zombies:
			_absorb(zombie)

	if not just_activated:
		for zombie in _detect_zombies(position_comp, _crush_shape, crush_box):
			if _absorb(zombie):
				chomp_time_left = CHOMP_DURATION

	chomp_time_left = maxf(chomp_time_left - delta, 0.0)
	position_comp.position_3d.x += _get_move_speed() * delta
	_update_water_transition(position_comp, delta)
	if position_comp.position_3d.x > board.get_grid_right_boundary() + 1.0:
		queue_free()

func _update_water_transition(position_comp: Position3DComponent, delta: float) -> void:
	var board := self.context as Board
	var in_pool_range := board.is_in_water(position_comp.position_3d)
	if in_pool_range and height_state == HeightState.Land:
		height_state = HeightState.Descending
		_spawn_transition_splash(&"zombie_splash")
		body.set_bottom_clip(water_clip_marker.global_position.y)
	elif not in_pool_range and height_state == HeightState.Water:
		height_state = HeightState.Ascending
		body.position.y = WATER_TRANSITION_PIXELS
		_spawn_transition_splash(&"plant_water")
		body.set_bottom_clip(water_clip_marker.global_position.y)
		_play_animation(&"Land")

	if height_state == HeightState.Descending:
		body.position.y = minf(body.position.y + WATER_TRANSITION_SPEED * delta, WATER_TRANSITION_PIXELS)
		if body.position.y >= WATER_TRANSITION_PIXELS:
			body.position.y = 0.0
			height_state = HeightState.Water
			body.clear_bottom_clip()
			_play_animation(&"Water")
	elif height_state == HeightState.Ascending:
		body.position.y = maxf(body.position.y - WATER_TRANSITION_SPEED * delta, 0.0)
		if body.position.y <= 0.0:
			height_state = HeightState.Land
			body.clear_bottom_clip()

func _spawn_transition_splash(sfx_id: StringName) -> void:
	var board := Global.game.battle.board
	var point := (Component.require_comp(self, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_water_surface_z(point)
	var water_position := board.coord_3d_to_2d(point)
	var splash := Global.entity_registry.create(&"splash", &"classic") as Splash
	splash.configure(Vector2(1.2, 0.8), z_index + 1)
	board.add_effect(splash, water_position)
	var drops := Global.entity_registry.create(&"planting_pool_particle", &"classic") as Node2D
	drops.z_as_relative = false
	drops.z_index = z_index + 1
	board.add_effect(drops, water_position)
	Global.audio_manager.play_sfx(sfx_id)

func _absorb(zombie: Zombie) -> bool:
	if not _can_mow(zombie, true):
		return false
	var health_comp := Component.get_comp(zombie, HealthComponent) as HealthComponent
	if health_comp == null:
		return false
	Global.audio_manager.play_sfx(&"shoop")
	_play_animation(&"Suck" if height_state == HeightState.Water else &"Landsuck")
	health_comp.take_damage(health_comp.get_current_total_health(), {
		"source": self,
		"corpse_mode": &"remove",
	})
	return true

func _detect_zombies(position_comp: Position3DComponent, shape: BoxShape3D,
		box: BoxRange3D) -> Array[Zombie]:
	var board := self.context as Board
	var by_id: Dictionary[int, Zombie] = {}
	for geometry_comp in board.intersect(shape, box.to_world(position_comp.position_3d).get_center()):
		var zombie := geometry_comp.get_parent() as Zombie
		if zombie and _can_mow(zombie, activated):
			by_id[zombie.get_instance_id()] = zombie
	var result: Array[Zombie] = []
	result.assign(by_id.values())
	return result

func _get_move_speed() -> float:
	if chomp_time_left <= 0.0:
		return BASE_SPEED
	var progress := 1.0 - chomp_time_left / CHOMP_DURATION
	var recovery := 2.0 * progress - 1.0
	return lerpf(CHOMP_SPEED, BASE_SPEED, recovery * recovery)

func _get_gizmo_center(box: BoxRange3D) -> Vector3:
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	return box.to_world(position_comp.position_3d).get_center()

func _play_base_animation() -> void:
	_play_animation(&"Water" if height_state == HeightState.Water else &"Land")

func _play_animation(animation_name: StringName, playing := true) -> void:
	animation_tree.active = true
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(animation_name)
	animation_tree.advance(0.0)
	animation_tree.active = playing

func save() -> Dictionary:
	var data := super.save()
	data["activated"] = activated
	data["height_state"] = height_state
	data["chomp_time_left"] = chomp_time_left
	data["body_y"] = body.position.y
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	data["animation"] = playback.get_current_node()
	data["animation_position"] = playback.get_current_play_position()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	activated = data.get("activated", activated)
	height_state = data.get("height_state", height_state)
	chomp_time_left = data.get("chomp_time_left", chomp_time_left)
	body.position.y = data.get("body_y", body.position.y)
	var animation_name := data.get("animation", &"Land") as StringName
	var animation_position := data.get("animation_position", 0.0) as float
	add_post_restore(func(_context: RestoreContext) -> void:
		_play_animation(animation_name, activated)
		animation_tree.active = true
		animation_tree.set("parameters/TimeSeek/seek_request", animation_position)
		animation_tree.advance(0.0)
		animation_tree.active = activated
		if height_state in [HeightState.Descending, HeightState.Ascending]:
			body.set_bottom_clip(water_clip_marker.global_position.y)
	)

func _can_mow(zombie: Zombie, running: bool) -> bool:
	if zombie is BalloonZombie and zombie.has_tag(&"airborne"):
		return false
	if zombie.faction != Character.Faction.Zombie or not GameplayQuery.is_alive(zombie) or zombie is Zomboss:
		return false
	if zombie.has_tag(&"untargetable") or zombie.has_tag(&"tangle_kelp_target"):
		return false
	return running or (not zombie is BungeeZombie and not zombie.has_tag(&"headless"))
