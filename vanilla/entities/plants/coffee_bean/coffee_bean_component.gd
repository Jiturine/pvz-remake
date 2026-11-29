class_name CoffeeBeanComponent extends Component
## 咖啡豆放置后等待、碎裂并为同格蘑菇启动唤醒流程。

## 放置1秒后开始碎裂
const CRUMBLE_DELAY := 1.0

var _started := false

var _elapsed := 0.0

var _activated := false

func _ready() -> void:
	(get_parent() as CoffeeBean).crumble_finished.connect(_on_crumble_finished)
	(get_parent() as CoffeeBean).placement_finished.connect(_on_placement_finished)

func _process(delta: float) -> void:
	if not enabled or not _started or _activated:
		return
	_elapsed += delta
	if _elapsed >= CRUMBLE_DELAY:
		_activate()

func save() -> Dictionary:
	return {
		"started": _started,
		"elapsed": _elapsed,
		"activated": _activated,
	}

func restore(data: Dictionary) -> void:
	_started = data.get("started", false)
	_elapsed = data.get("elapsed", 0.0)
	_activated = data.get("activated", false)

func _activate() -> void:
	var board := (get_parent() as Entity).context as Board
	if _activated or not enabled:
		return
	var bean := get_parent() as CoffeeBean
	var coord_value: Variant = board.find_plant_grid_coord(bean)
	assert(coord_value != null, "CoffeeBean 必须注册到植物网格。")
	var target := find_sleeping_plant(board, coord_value, bean)
	_activated = true
	if bean.shadow:
		bean.shadow.hide()
	bean.start_crumble()
	Global.audio_manager.play_sfx(&"coffee")
	# 等待期间目标可能已经消失或醒来，咖啡豆仍正常播完碎裂动画。
	if target != null:
		(Component.require_comp(target, MushroomWakeupComponent) as MushroomWakeupComponent).begin_wakeup()

static func find_sleeping_plant(board: Board, coord: Vector2i, excluded: Plant = null) -> Plant:
	for plant in board.get_plants_at(coord):
		if plant != excluded and not plant.is_queued_for_deletion() and plant.is_sleeping:
			return plant
	return null

func _on_crumble_finished() -> void:
	(get_parent() as CoffeeBean).queue_free()

func _on_placement_finished() -> void:
	_started = true
