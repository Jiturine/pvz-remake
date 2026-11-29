class_name BlinkComponent extends Component
## 按随机间隔动画数中眨眼的组件

## 每个变体包含 OneShot 的 request_path、active_path，以及动画的 seek_path、position_path 和选择权重 weight
## 未指定 active_path 时从 request_path 推导。
## seek_path、position_path 用于恢复正在播放的眨眼，时间单位为秒
var variants: Array[Dictionary] = []

## 后续两次尝试之间的随机秒数；尝试被短暂冲突阻止时也重新计时。
var interval_range := Vector2(4.0, 8.0)

## 首次尝试的随机秒数，可与后续间隔不同。
var initial_interval_range := Vector2(4.0, 8.0)

## 射击等互斥 OneShot 的 active 参数；冲突时中止眨眼，但继续倒计时。
var blocked_active_paths: Array[StringName] = []

## 可选的状态机 playback 路径；与 allowed_states 一起限制眨眼时机。
var state_machine_path: StringName

## 非允许状态会中止眨眼并暂停倒计时；留空表示不限制状态。
var allowed_states: Array[StringName] = []

## -1 表示尚未安排首次尝试；读档保留剩余秒数，不重新随机。
var time_left := -1.0

## 动画树结构由实体场景固定，只收集一次参数名，避免逐帧反射扫描。
var _parameter_paths: Dictionary[StringName, bool] = {}

func _ready() -> void:
	for property in _animation_tree().get_property_list():
		_parameter_paths[StringName(property.name)] = true
	if time_left < 0.0:
		time_left = _random_interval(initial_interval_range)

func _process(delta: float) -> void:
	var entity := get_parent() as Character
	if not enabled or not entity.placed:
		return

	var tree := _animation_tree()
	if tree == null: return

	# 睡眠、未武装等长期状态暂停眨眼计时；射击等短暂冲突只取消当前眨眼，
	# 但倒计时仍继续，和原版到点后重新安排下一次尝试的行为一致。
	if not _is_allowed_state(tree):
		_abort_active_blinks(tree)
		return
	var blocked := _is_blocked(tree)
	if blocked:
		_abort_active_blinks(tree)

	time_left = maxf(time_left - delta, 0.0)
	if time_left > 0.0:
		return

	# 原版即使本次因射击或特殊状态失败，也会重新安排下一次尝试。
	time_left = _random_interval(interval_range)
	if not blocked and _active_variant(tree) == -1:
		_request_variant(tree, _choose_variant())

func initialize(data: Dictionary) -> void:
	_apply_config(data)
	if time_left < 0.0:
		time_left = _random_interval(initial_interval_range)

func save() -> Dictionary:
	var tree := _animation_tree()
	var active_variant := _active_variant(tree) if tree else -1
	var active_position := 0.0
	if active_variant >= 0:
		var position_path: StringName = variants[active_variant].get("position_path", StringName())
		if _parameter_paths.has(position_path):
			active_position = tree.get(position_path)
	return {
		"variants": variants.duplicate(true),
		"interval_range": interval_range,
		"initial_interval_range": initial_interval_range,
		"blocked_active_paths": blocked_active_paths.duplicate(),
		"state_machine_path": state_machine_path,
		"allowed_states": allowed_states.duplicate(),
		"time_left": time_left,
		"active_variant": active_variant,
		"active_position": active_position,
	}

func restore(data: Dictionary) -> void:
	_apply_config(data)
	time_left = data.get("time_left", time_left)
	var active_variant: int = data["active_variant"]
	var active_position: float = data["active_position"]
	# 动画节点及实体状态在第二阶段才准备完成，此时再恢复 OneShot 与播放位置。
	if active_variant >= 0:
		add_post_restore(func(_context: RestoreContext) -> void:
			_request_variant(_animation_tree(), active_variant, active_position)
		)

func _apply_config(data: Dictionary) -> void:
	variants.assign(data.get("variants", variants))
	interval_range = data.get("interval_range", interval_range)
	initial_interval_range = data.get("initial_interval_range", interval_range)
	blocked_active_paths.assign(data.get("blocked_active_paths", blocked_active_paths))
	state_machine_path = data.get("state_machine_path", state_machine_path)
	allowed_states.assign(data.get("allowed_states", allowed_states))

## 部分共用配置含有当前动画树没有的参数，按首次入树时收集的路径跳过。
func _is_blocked(tree: AnimationTree) -> bool:
	for path in blocked_active_paths:
		if _parameter_paths.has(path) and tree.get(path):
			return true
	return false


func _is_allowed_state(tree: AnimationTree) -> bool:
	if not state_machine_path.is_empty() and not allowed_states.is_empty():
		var playback := tree.get(state_machine_path) as AnimationNodeStateMachinePlayback
		if playback == null or not allowed_states.has(playback.get_current_node()):
			return false
	return true


## 权重为相对比例；空列表不触发动画，全部为零时使用首个变体。
func _choose_variant() -> int:
	if variants.is_empty():
		return -1
	var total_weight := 0.0
	for variant in variants:
		total_weight += maxf(float(variant.get("weight", 1.0)), 0.0)
	if total_weight <= 0.0:
		return 0
	var hit := randf() * total_weight
	for index in variants.size():
		hit -= maxf(float(variants[index].get("weight", 1.0)), 0.0)
		if hit <= 0.0:
			return index
	return variants.size() - 1


## 恢复播放时先触发 OneShot，再将其内部动画跳到存档位置。
func _request_variant(tree: AnimationTree, index: int, position := -1.0) -> void:
	if index < 0 or index >= variants.size():
		return
	var variant := variants[index]
	var request_path: StringName = variant.get("request_path", StringName())
	if not _parameter_paths.has(request_path):
		return
	tree.set(request_path, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if position >= 0.0:
		var seek_path: StringName = variant.get("seek_path", StringName())
		if _parameter_paths.has(seek_path):
			tree.set(seek_path, position)


func _active_variant(tree: AnimationTree) -> int:
	if tree == null:
		return -1
	for index in variants.size():
		var active_path := _active_path(variants[index])
		if _parameter_paths.has(active_path) and tree.get(active_path):
			return index
	return -1


func _abort_active_blinks(tree: AnimationTree) -> void:
	for variant in variants:
		var active_path := _active_path(variant)
		if not _parameter_paths.has(active_path) or not tree.get(active_path):
			continue
		var request_path: StringName = variant.get("request_path", StringName())
		if _parameter_paths.has(request_path):
			tree.set(request_path, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func _active_path(variant: Dictionary) -> StringName:
	var explicit_path: StringName = variant.get("active_path", StringName())
	if not explicit_path.is_empty():
		return explicit_path
	var request_path := String(variant.get("request_path", StringName()))
	return StringName(request_path.trim_suffix("/request") + "/active")


func _animation_tree() -> AnimationTree:
	return (get_parent() as Character).animation_tree


func _random_interval(value_range: Vector2) -> float:
	return randf_range(minf(value_range.x, value_range.y), maxf(value_range.x, value_range.y))
