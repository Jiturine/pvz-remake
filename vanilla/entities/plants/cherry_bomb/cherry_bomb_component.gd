class_name CherryBombComponent extends Component
## 管理樱桃炸弹的引信、爆炸伤害、表现效果。

## 爆炸范围 Gizmo 的显示颜色。
const BLAST_GIZMO_COLOR := Color(1.0, 0.15, 0.05)

## 从开始引爆到造成伤害的时间(秒)。
var fuse_duration := 1.0

## 爆炸球形范围的半径。
var blast_radius := 115.0 / 80.0

## 爆炸造成的灰烬伤害。
var damage := 1800

## 当前引信的剩余时间，单位为秒。
var fuse_time_left := 1.0

## 引信开始后的累计时间，用于生成可恢复的抖动轨迹。
var elapsed := 0.0

## 当前实例的抖动相位，避免所有樱桃炸弹使用相同轨迹。
var jitter_phase := 0.0

## 是否已经启动引信。
var started := false

## 是否已经执行爆炸，防止同一帧重复触发。
var exploded := false

# 在 GizmoManager 中注册的爆炸范围标识。
var _blast_gizmo_id := -1

func _ready() -> void:
	if jitter_phase == 0.0:
		jitter_phase = randf_range(0.01, TAU)

func _process(delta: float) -> void:
	var cherry := get_parent() as CherryBomb
	if not enabled or not cherry.placed or exploded:
		return
	if not started:
		_start_fuse()
	elapsed += delta
	_apply_jitter()
	fuse_time_left = maxf(fuse_time_left - delta, 0.0)
	if fuse_time_left <= 0.0:
		_explode()

## 使用实体定义中的数据初始化引信时长和爆炸范围。
func initialize(data: Dictionary) -> void:
	fuse_duration = data.get("fuse_duration", fuse_duration)
	blast_radius = data.get("blast_radius", blast_radius)
	damage = data.get("damage", damage)
	fuse_time_left = fuse_duration

## 保存引信进度和确定抖动表现所需的运行时状态。
func save() -> Dictionary:
	return {
		"fuse_duration": fuse_duration, 
		"blast_radius": blast_radius, 
		"damage": damage,
		"fuse_time_left": fuse_time_left, 
		"elapsed": elapsed,
		"jitter_phase": jitter_phase, 
		"started": started
	}

## 恢复引信进度，并在节点进入场景树后续播爆炸动画。
func restore(data: Dictionary) -> void:
	fuse_duration = data.get("fuse_duration", fuse_duration)
	blast_radius = data.get("blast_radius", blast_radius)
	damage = data.get("damage", damage)
	fuse_time_left = data.get("fuse_time_left", fuse_time_left)
	elapsed = data.get("elapsed", elapsed)
	jitter_phase = data.get("jitter_phase", jitter_phase)
	started = data.get("started", false)
	_apply_jitter()
	
## 实体进入场地时注册爆炸范围 Gizmo。
func enter_context(_context: Node) -> void:
	if _blast_gizmo_id != -1:
		return
	_blast_gizmo_id = Global.gizmo_manager.add_sphere(
		self, _get_center, func() -> float: return blast_radius,
		BLAST_GIZMO_COLOR, &"attack",
	)

## 实体退出场地时注销爆炸范围 Gizmo。
func exit_context() -> void:
	if _blast_gizmo_id != -1:
		Global.gizmo_manager.remove(_blast_gizmo_id)
		_blast_gizmo_id = -1
	
## 立即引爆已经种入场地的樱桃炸弹。
## 供碾压等外部机制调用；重复调用或组件被禁用时不会再次爆炸。
func explode_immediately() -> void:
	var cherry := get_parent() as CherryBomb
	if enabled and cherry.placed and not exploded:
		_explode()

# 启动爆炸动画和引信音效。
func _start_fuse() -> void:
	started = true
	(get_parent() as CherryBomb).start_explode_animation()
	Global.audio_manager.play_sfx(&"reverse_explosion")

# 根据累计时间计算确定性的抖动偏移。
func _apply_jitter() -> void:
	var body := (get_parent() as Character).body
	body.position = Vector2(
		sin(elapsed * 91.0 + jitter_phase),
		cos(elapsed * 113.0 + jitter_phase * 1.7),
	)

# 结算范围伤害、表现效果和实体清理。
func _explode() -> void:
	var board := (get_parent() as Entity).context as Board
	exploded = true
	var cherry := get_parent() as CherryBomb
	var hit_zombies := {}
	for entity in _find_targets():
		# 空间查询可能命中同一僵尸的多个几何体，一次爆炸只计一次。
		if hit_zombies.has(entity):
			continue
		if entity is Zombie:
			hit_zombies[entity] = true
		var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
		health_comp.take_damage(damage, {"source": cherry, "damage_type": &"ash"})
	if hit_zombies.size() >= 10:
		Global.game.achievement_manager.unlock(&"vanilla:explodonator")
	_spawn_powie(cherry)
	Global.audio_manager.play_sfx(&"cherrybomb")
	Global.audio_manager.play_sfx(&"juicy")
	var camera := board.camera as MainGameCamera
	if camera:
		camera.shake(Vector2(3.0, -4.0), 0.12)
	board.remove_plant_entity(cherry)
	cherry.queue_free()

# 查询爆炸范围内可受到伤害的敌方实体。
func _find_targets() -> Array[Entity]:
	var board := (get_parent() as Entity).context as Board
	var result: Array[Entity] = []
	var cherry := get_parent() as CherryBomb
	var position_comp := Component.require_comp(cherry, Position3DComponent) as Position3DComponent
	var shape := SphereShape3D.new()
	shape.radius = blast_radius
	var geo_comps := board.intersect(shape, position_comp.position_3d)
	for geo_comp in geo_comps:
		var entity := geo_comp.get_parent() as Character
		if not entity or entity.faction == cherry.faction:
			continue
		if GameplayQuery.is_alive(entity):
			result.append(entity)
	return result

# 创建原版樱桃炸弹的爆炸云效果。
func _spawn_powie(cherry: CherryBomb) -> void:
	var board := (get_parent() as Entity).context as Board
	var effect := Global.entity_registry.create(&"powie") as Powie
	board.add_effect(effect, cherry.powie_marker.global_position)

# 返回 Gizmo 使用的爆炸中心。
func _get_center() -> Vector3:
	return (Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).position_3d
