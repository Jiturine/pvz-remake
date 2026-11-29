class_name ZombiePreview extends RefCounted
## 根据已经生成的波次清单，在开场右侧摆放本关僵尸预览

const GRID_SIZE := 5
const PREVIEW_CAPACITY := 10

const PREVIEW_MIN := Vector2(1130.0, 160.0)
const PREVIEW_MAX := Vector2(1350.0, 560.0)

const LARGE_ZOMBIES: Array[StringName] = [&"gargantuar", &"giga_gargantuar"]
const SINGLE_PREVIEW_ZOMBIES: Array[StringName] = [&"bungee_zombie", &"bobsled_zombie"]
const EXCLUDED_ZOMBIES: Array[StringName] = [&"flag_zombie"]

var waves_data: Array[Array] = []
var board: Board
var _previews: Array[Zombie] = []
var _entry_ids: Dictionary[Zombie, StringName] = {}

## 预览专用的本地点击矩形；自定义僵尸可在展示前覆盖。
var hit_rects: Dictionary[StringName, Rect2] = {
	&"gargantuar": Rect2(-60, -200, 130, 200),
	&"giga_gargantuar": Rect2(-60, -200, 130, 200),
	&"zomboni": Rect2(-90, -170, 190, 170),
	&"catapult_zombie": Rect2(-90, -170, 190, 170),
	&"bungee_zombie": Rect2(-35, -150, 75, 150),
}

## 默认按实体 ID 对应图鉴；特殊内容可明确指定另一个条目。
var almanac_entry_ids: Dictionary[StringName, StringName] = {}

## 本关最多展示的僵尸数量
var preview_capacity := PREVIEW_CAPACITY

## 普通预览僵尸在格点附近的随机散布半径
var position_jitter_px := 7

func _init(p_board: Board) -> void:
	board = p_board

func show() -> void:
	clear()
	var counts: Dictionary[StringName, int] = {}
	var total := 0
	for wave in waves_data:
		for value in wave:
			var zombie_id := StringName(value)
			if EXCLUDED_ZOMBIES.has(zombie_id):
				continue
			if zombie_id == &"zombie_yeti":
				continue
			if zombie_id == &"bobsled_zombie":
				continue
			counts[zombie_id] = counts.get(zombie_id, 0) + 1
			total += 1
			if SINGLE_PREVIEW_ZOMBIES.has(zombie_id):
				counts[zombie_id] = 1
	if total == 0:
		return

	var occupied: Array[bool] = []
	occupied.resize(GRID_SIZE * GRID_SIZE)
	var ordered_types := _sort_types(counts.keys())
	# 先占用巨人和冰车的大空间，再安排普通体型
	for zombie_id in ordered_types:
		if LARGE_ZOMBIES.has(zombie_id) or zombie_id == &"zomboni":
			_place_one(zombie_id, occupied)
	for zombie_id in ordered_types:
		if LARGE_ZOMBIES.has(zombie_id) or zombie_id == &"zomboni":
			continue
		var preview_count := clampi(
			int(counts[zombie_id]) * preview_capacity / total,
			1,
			int(counts[zombie_id]),
		)
		for _index in preview_count:
			_place_one(zombie_id, occupied)
	# 泳池场地始终额外展示一只鸭子泳圈僵尸
	if board.has_water_rows():
		_place_one(&"normal_zombie", occupied, true)

func clear() -> void:
	for zombie in _previews:
		if is_instance_valid(zombie):
			zombie.queue_free()
	_previews.clear()
	_entry_ids.clear()

## 在视口坐标中命中预览，重叠时优先选择脚底位置更靠下的僵尸。
func hit_test(screen_position: Vector2) -> Zombie:
	var result: Zombie
	for zombie in _previews:
		if not is_instance_valid(zombie) or zombie.is_queued_for_deletion() or not zombie.is_visible_in_tree():
			continue
		if get_screen_rect(zombie).has_point(screen_position):
			if result == null or zombie.global_position.y > result.global_position.y:
				result = zombie
	return result

func get_screen_rect(zombie: Zombie) -> Rect2:
	var rect: Rect2 = hit_rects.get(zombie.entity_id, Rect2(-30, -125, 65, 125))
	return zombie.get_global_transform_with_canvas() * rect

## 名称查询保留未开放条目；是否允许查看由调用方判断。
func get_almanac_entry(zombie: Zombie) -> AlmanacEntry:
	return Global.game.almanac_manager.entries.get(_entry_ids.get(zombie, &"")) as AlmanacEntry

func _place_one(
	zombie_id: StringName,
	occupied: Array[bool],
	pool_preview: bool = false,
) -> void:
	var cell := _pick_cell(zombie_id, occupied)
	if zombie_id != &"bungee_zombie":
		_set_occupied(cell.x, cell.y, occupied)
	if LARGE_ZOMBIES.has(zombie_id):
		_set_occupied(cell.x - 1, cell.y, occupied)
		_set_occupied(cell.x, cell.y - 1, occupied)
		_set_occupied(cell.x - 1, cell.y - 1, occupied)

	var zombie := Global.entity_registry.create_without_components(zombie_id) as Zombie
	if zombie == null:
		return
	board.zombies_node.add_child(zombie)
	if pool_preview and zombie is NormalZombieBase:
		(zombie as NormalZombieBase).set_ducky_tube_visible(true)
	zombie.global_position = _get_preview_position(zombie_id, cell)
	_setup_street_preview(zombie)
	_previews.append(zombie)
	var subject_id := &"ducky_tube_zombie" if pool_preview else zombie_id
	var entry_id := StringName(subject_id if ":" in subject_id else "vanilla:%s" % subject_id)
	entry_id = almanac_entry_ids.get(subject_id, entry_id)
	if not Global.game.almanac_manager.entries.has(entry_id):
		for entry in Global.game.almanac_manager.entries.values():
			if entry is AlmanacZombieEntry and entry.entity_id == subject_id:
				entry_id = entry.entry_id
				break
	_entry_ids[zombie] = entry_id

func _setup_street_preview(zombie: Zombie) -> void:
	zombie.is_idle = true
	zombie.setup_preview()
	if zombie.shadow:
		zombie.shadow.show()
	if zombie.has_method(&"show_street_preview"):
		zombie.call(&"show_street_preview")
	zombie.animation_player.active = true
	zombie.animation_tree.active = true

func _pick_cell(zombie_id: StringName, occupied: Array[bool]) -> Vector2i:
	if zombie_id == &"bungee_zombie":
		return Vector2i.ZERO
	var candidates: Array[Vector2i] = []
	for x in GRID_SIZE:
		for y in GRID_SIZE:
			if _can_use_cell(zombie_id, x, y, occupied):
				candidates.append(Vector2i(x, y))
	return candidates.pick_random() if not candidates.is_empty() else Vector2i(2, 2)

func _can_use_cell(zombie_id: StringName, x: int, y: int, occupied: Array[bool]) -> bool:
	if _is_occupied(x, y, occupied):
		return false
	if LARGE_ZOMBIES.has(zombie_id):
		if x == 0 or y == 0 or _is_occupied(x - 1, y, occupied) \
				or _is_occupied(x, y - 1, occupied) or _is_occupied(x - 1, y - 1, occupied):
			return false
	if x == 4 and y == 0:
		return false
	if zombie_id == &"zomboni" and x != 4:
		return false
	if (LARGE_ZOMBIES.has(zombie_id) or zombie_id in [
		&"zomboni", &"bobsled_zombie", &"pole_vaulting_zombie",
	]) and (x == 0 or (x == 1 and y == 0)):
		return false
	if board is RoofDay and x == 0 and y == 0:
		return false
	if x == 0 and board.has_water_rows():
		return false
	return true

func _get_preview_position(zombie_id: StringName, cell: Vector2i) -> Vector2:
	if zombie_id == &"bungee_zombie":
		return Vector2(PREVIEW_MAX.x, PREVIEW_MIN.y)
	if zombie_id == &"bobsled_zombie":
		return Vector2(PREVIEW_MAX.x, PREVIEW_MAX.y)
	var result := Vector2(
		lerpf(PREVIEW_MIN.x, PREVIEW_MAX.x, float(cell.x) / (GRID_SIZE - 1)),
		lerpf(PREVIEW_MIN.y, PREVIEW_MAX.y, float(cell.y) / (GRID_SIZE - 1)),
	)
	if cell.x % 2 == 1:
		result.y += 20.0
	if board is RoofDay:
		result.y -= cell.y * 2.0 - cell.x * 7.0 + 30.0
	if zombie_id == &"zomboni":
		result += Vector2(-30.0, -10.0)
	elif LARGE_ZOMBIES.has(zombie_id):
		result.x += randi_range(-20, -6)
	else:
		result += Vector2(
			randi_range(-position_jitter_px, position_jitter_px),
			randi_range(-position_jitter_px, position_jitter_px),
		)
	return result.clamp(PREVIEW_MIN, PREVIEW_MAX)

func _sort_types(values: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(values)
	result.sort_custom(func(a: StringName, b: StringName) -> bool:
		return int(Global.game.zombie_preview_order.get(a, 999)) < int(Global.game.zombie_preview_order.get(b, 999))
	)
	return result

func _is_occupied(x: int, y: int, occupied: Array[bool]) -> bool:
	return x < 0 or y < 0 or x >= GRID_SIZE or y >= GRID_SIZE \
		or occupied[y * GRID_SIZE + x]

func _set_occupied(x: int, y: int, occupied: Array[bool]) -> void:
	if x >= 0 and y >= 0 and x < GRID_SIZE and y < GRID_SIZE:
		occupied[y * GRID_SIZE + x] = true
