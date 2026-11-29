class_name GargantuarComponent extends Component
## 管理巨人僵尸投掷小鬼的功能组件

## 投掷距离参考横坐标与最小距离（格）
var throw_reference_x := (360.0 + 65.802643 - 40.0) / 80.0
var min_throw_distance := 40.0 / 80.0

## 距离超过阈值时，随机缩短至多指定格数。
var random_distance_threshold := 140.0 / 80.0
var random_distance_reduction := 100.0 / 80.0

## 低于此生命比例后允许投出背上的小鬼
var throw_health_ratio := 0.5

var has_imp := true

func _ready() -> void:
	process_priority = -1
	var gargantuar := get_parent() as Gargantuar
	gargantuar.throw_animation_trigger.connect(_throw_imp)
	gargantuar.throw_animation_end.connect(_finish_throw)

func _process(_delta: float) -> void:
	if not enabled or not has_imp:
		return
	var gargantuar := get_parent() as Gargantuar
	if not GameplayQuery.is_alive(gargantuar) or gargantuar.animation_state != Gargantuar.AnimationState.Walk:
		return
	var health_comp := Component.require_comp(gargantuar, HealthComponent) as HealthComponent
	var position_comp := Component.require_comp(gargantuar, Position3DComponent) as Position3DComponent
	var throw_distance := position_comp.position_3d.x - throw_reference_x
	if health_comp.current_health < health_comp.max_health * throw_health_ratio and throw_distance > min_throw_distance + 0.00001:
		gargantuar.start_throw()

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	throw_reference_x = data.get("throw_reference_x", throw_reference_x)
	min_throw_distance = data.get("min_throw_distance", min_throw_distance)
	random_distance_threshold = data.get("random_distance_threshold", random_distance_threshold)
	random_distance_reduction = data.get("random_distance_reduction", random_distance_reduction)
	throw_health_ratio = data.get("throw_health_ratio", throw_health_ratio)

func save() -> Dictionary:
	var data := super.save()
	data["throw_reference_x"] = throw_reference_x
	data["min_throw_distance"] = min_throw_distance
	data["random_distance_threshold"] = random_distance_threshold
	data["random_distance_reduction"] = random_distance_reduction
	data["throw_health_ratio"] = throw_health_ratio
	data["has_imp"] = has_imp
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	throw_reference_x = data["throw_reference_x"]
	min_throw_distance = data["min_throw_distance"]
	random_distance_threshold = data["random_distance_threshold"]
	random_distance_reduction = data["random_distance_reduction"]
	throw_health_ratio = data["throw_health_ratio"]
	has_imp = data["has_imp"]
	if not has_imp:
		(get_parent() as Gargantuar).hide_carried_imp()

func _throw_imp() -> void:
	var board := (get_parent() as Entity).context as Board
	var gargantuar := get_parent() as Gargantuar
	if not enabled or not has_imp or not GameplayQuery.is_alive(gargantuar) or gargantuar.animation_state != Gargantuar.AnimationState.Throw or gargantuar.get_current_animation_info().delta <= 0.0:
		return
	var position_comp := Component.require_comp(gargantuar, Position3DComponent) as Position3DComponent
	var imp := Global.entity_registry.create(&"imp", &"classic") as Imp
	if imp == null:
		return
	imp.animation_state = Imp.AnimationState.Thrown
	imp.faction = gargantuar.faction
	imp.direction = gargantuar.direction
	var imp_position_comp := Component.require_comp(imp, Position3DComponent) as Position3DComponent
	imp_position_comp.position_3d = position_comp.position_3d + board.coord_2d_to_3d_in_xoz(
		gargantuar.imp_throw_marker.global_position - gargantuar.global_position)
	# 原版小鬼从巨人 mPosX - 133 生成，补偿两者不同的动画根原点。
	imp_position_comp.position_3d.x = position_comp.position_3d.x \
		+ gargantuar.direction * (133.0 + 65.802643 - 67.924576) / 80.0
	var distance := position_comp.position_3d.x - throw_reference_x
	var minimum := min_throw_distance
	if board is RoofDay:
		distance -= 180.0 / 80.0
		minimum -= 180.0 / 80.0
	if distance < minimum:
		distance = minimum
	elif distance > random_distance_threshold:
		distance -= randf_range(0.0, random_distance_reduction)
	var target_x := imp_position_comp.position_3d.x + gargantuar.direction * distance
	board.add_entity(imp)
	(Component.require_comp(imp, ImpMovementComponent) as ImpMovementComponent).throw_to(target_x)
	imp.place()
	has_imp = false
	gargantuar.hide_carried_imp()
	Global.audio_manager.play_sfx(&"gargantuar_swing")
	Global.audio_manager.play_sfx(&"imp")

func _finish_throw() -> void:
	var gargantuar := get_parent() as Gargantuar
	if GameplayQuery.is_alive(gargantuar) and gargantuar.animation_state == Gargantuar.AnimationState.Throw:
		gargantuar.start_walk()
