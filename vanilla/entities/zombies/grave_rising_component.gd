class_name GraveRisingComponent extends Component
## 僵尸出土的功能组件，出土期间暂停移动、攻击、碰撞和姿势动画

## 整个出土阶段的持续时间（秒），包含地下等待时间。
var duration := 1.5

## 初始埋深（格）
var depth := 2.5

## 真正抬升所占的末尾时间比例；设为 1 时从阶段开始便抬升。
var rise_portion := 0.5 / 1.5

## 出土粒子，留空时跳过
var rise_effect_id: StringName = &"zombie_rise"

## 出土音效，留空时跳过
var rise_sfx_id: StringName = &"gravestone_rumble"

var elapsed := 0.0

## 开始出土前记录的目标高度
var surface_z := 0.0

var initialized := false

# 出土时让所有身体轨道参与裁剪，结束后再恢复场景原有配置
var _temporarily_included_clip_roots: Array[Node] = []

func _process(delta: float) -> void:
	if not enabled or not initialized:
		return
	elapsed = minf(elapsed + delta, duration)
	_apply_height()
	if elapsed >= duration:
		_finish_rising()

func initialize(data: Dictionary) -> void:
	duration = data.get("duration", duration)
	depth = data.get("depth", depth)
	rise_portion = data.get("rise_portion", rise_portion)
	rise_effect_id = data.get("rise_effect_id", rise_effect_id)
	rise_sfx_id = data.get("rise_sfx_id", rise_sfx_id)

func enter_context(_context: Node) -> void:
	if not (get_parent() as Entity).is_restoring:
		_begin_rising()

func save() -> Dictionary:
	return {
		"duration": duration,
		"depth": depth,
		"rise_portion": rise_portion,
		"rise_effect_id": rise_effect_id,
		"rise_sfx_id": rise_sfx_id,
		"elapsed": elapsed,
		"surface_z": surface_z,
		"initialized": initialized,
	}

func restore(data: Dictionary) -> void:
	duration = data.get("duration", duration)
	depth = data.get("depth", depth)
	rise_portion = data.get("rise_portion", rise_portion)
	rise_effect_id = data.get("rise_effect_id", rise_effect_id)
	rise_sfx_id = data.get("rise_sfx_id", rise_sfx_id)
	elapsed = data.get("elapsed", elapsed)
	surface_z = data.get("surface_z", surface_z)
	initialized = data.get("initialized", initialized)
	add_post_restore(func(_context: RestoreContext) -> void:
		if not initialized:
			_begin_rising()
		else:
			var finished := elapsed >= duration
			_set_combat_enabled(finished)
			_set_animation_paused(not finished)
			if not finished:
				_include_all_visuals_in_clip()
				_apply_height()
	)

func _begin_rising() -> void:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	surface_z = position_comp.position_3d.z
	initialized = true
	if not rise_sfx_id.is_empty():
		Global.audio_manager.play_sfx(rise_sfx_id)
	_set_combat_enabled(false)
	_set_animation_paused(true)
	_include_all_visuals_in_clip()
	_apply_height()
	_spawn_rise_effect(position_comp)

func _apply_height() -> void:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	var progress := clampf(elapsed / maxf(duration, 0.0001), 0.0, 1.0)
	var rise_start := 1.0 - clampf(rise_portion, 0.0001, 1.0)
	var rise_progress := clampf(inverse_lerp(rise_start, 1.0, progress), 0.0, 1.0)
	position_comp.position_3d.z = surface_z - depth * (1.0 - rise_progress)
	position_comp.calc_position_2d()
	_apply_surface_clip(position_comp)


func _finish_rising() -> void:
	_apply_height()
	_set_combat_enabled(true)
	_set_animation_paused(false)
	var character := get_parent() as Character
	if character and character.body:
		character.body.clear_bottom_clip()
	_restore_clip_exclusions()
	enabled = false


func _apply_surface_clip(position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	var character := get_parent() as Character
	if not character or not character.body or not board:
		return
	var surface_position := position_comp.position_3d
	surface_position.z = surface_z
	var surface_global_y := board.coord_3d_to_2d(surface_position).y
	character.body.set_bottom_clip(surface_global_y)

func _include_all_visuals_in_clip() -> void:
	var character := get_parent() as Character
	if not character or not character.body or not _temporarily_included_clip_roots.is_empty():
		return
	for root in character.body.clip_excluded_roots.duplicate():
		if not is_instance_valid(root):
			continue
		_temporarily_included_clip_roots.append(root)
		character.body.set_clip_excluded(root, false)


func _restore_clip_exclusions() -> void:
	var character := get_parent() as Character
	if character and character.body:
		for root in _temporarily_included_clip_roots:
			if is_instance_valid(root):
				character.body.set_clip_excluded(root, true)
	_temporarily_included_clip_roots.clear()


func _spawn_rise_effect(position_comp: Position3DComponent) -> void:
	var board := (get_parent() as Entity).context as Board
	if rise_effect_id.is_empty() or board == null:
		return
	var effect := Global.entity_registry.create(rise_effect_id) as Node2D
	var surface_position := position_comp.position_3d
	# 使用僵尸的平面中心和实际地表高度，不跟随身体的出土高度。
	surface_position.z = surface_z
	effect.z_index = (get_parent() as Entity).z_index + 1
	board.add_effect(
		effect,
		board.coord_3d_to_2d(surface_position),
	)


func _set_animation_paused(value: bool) -> void:
	var character := get_parent() as Character
	if not character:
		return
	if value:
		character.set_animation_timescale_modifier(&"grave_rising", 0.0)
	else:
		character.remove_animation_timescale_modifier(&"grave_rising")


func _set_combat_enabled(value: bool) -> void:
	# 几何组件阻塞，使尚未出土的僵尸不进入战斗碰撞检测
	for child in get_parent().get_children():
		if child is MovementComponent or child is AttackComponent or child is GeometryComponent:
			(child as Component).set_blocked(&"grave_rising", not value)
