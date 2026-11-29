class_name JackInTheBoxZombieComponent extends Component
## 小丑僵尸随机开盒爆炸的功能组件

## 爆炸结算前触发
signal exploding(origin: Vector3)

## 开盒动画结束后的等待时间（秒）
var explode_delay := 0.564

## 对范围内敌方角色的爆炸伤害
var attack_damage := 1800

## 爆炸半径（格）
var explosion_radius := 115.0 / 80.0

## 开始开盒前的随机倒计时（秒）
var open_time_left := 0.0

## 负数表示尚未进入动画结束后的等待阶段。
var explode_time_left := -1.0
var popping := false
var has_box := true

func _ready() -> void:
	Global.audio_manager.bind_sfx(self, &"jackinthebox", func() -> bool:
		var entity := get_parent() as Character
		return entity.placed and not entity.is_restoring and entity.context is Board and enabled and has_box and not popping and GameplayQuery.is_alive(entity) and not GameplayQuery.is_dying(entity)
	, true)
	var zombie := get_parent() as JackInTheBoxZombie
	zombie.animation_pop_surprise.connect(_on_surprise)
	zombie.animation_pop_end.connect(_on_pop_end)
	if not zombie.is_restoring:
		var distance_px := randf_range(450.0, 750.0)
		if randi_range(0, 19) == 0:
			distance_px /= 3.0
		open_time_left = distance_px / randf_range(0.66, 0.68) * 0.47 / 100.0

func _process(delta: float) -> void:
	var zombie := get_parent() as JackInTheBoxZombie
	if not enabled or not has_box or not GameplayQuery.is_alive(zombie) or GameplayQuery.is_dying(zombie):
		return
	# 原版被冰冻/黄油定身时不推进阶段计时；单纯寒冷仍正常倒计时。
	if is_zero_approx(zombie.get_effective_animation_timescale()):
		return
	if not popping:
		open_time_left -= delta
		if open_time_left <= 0.0:
			_start_pop()
		return
	if explode_time_left >= 0.0:
		explode_time_left -= delta
		if explode_time_left <= 0.0:
			_explode(zombie)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	explode_delay = data.get("explode_delay", explode_delay)
	attack_damage = data.get("attack_damage", attack_damage)
	explosion_radius = data.get("explosion_radius", explosion_radius)
	
func save() -> Dictionary:
	return {
		"explode_delay": explode_delay,
		"attack_damage": attack_damage,
		"explosion_radius": explosion_radius,
		"open_time_left": open_time_left,
		"explode_time_left": explode_time_left,
		"popping": popping,
		"has_box": has_box,
	}

func restore(data: Dictionary) -> void:
	explode_delay = data["explode_delay"]
	attack_damage = data["attack_damage"]
	explosion_radius = data["explosion_radius"]
	open_time_left = data["open_time_left"]
	explode_time_left = data["explode_time_left"]
	popping = data.get("popping", false)
	has_box = data["has_box"]
	add_post_restore(func(_context: RestoreContext) -> void:
		if not has_box:
			(get_parent() as JackInTheBoxZombie).hide_box()
	)

func lose_box() -> void:
	has_box = false
	(get_parent() as JackInTheBoxZombie).hide_box()

func _start_pop() -> void:
	popping = true
	explode_time_left = -1.0
	# 开盒接管行为，清除大蒜反应的暂停，避免爆炸倒计时被永久停住。
	(Component.require_comp(get_parent(), JackInTheBoxAttackComponent) as JackInTheBoxAttackComponent).finish_garlic_reaction()
	(get_parent() as JackInTheBoxZombie).start_pop()
	Global.audio_manager.play_sfx(&"boing")

func _on_surprise() -> void:
	if popping and GameplayQuery.is_alive(get_parent() as JackInTheBoxZombie):
		Global.audio_manager.play_sfx(&"jack_surprise")

func _on_pop_end() -> void:
	var zombie := get_parent() as JackInTheBoxZombie
	if popping and explode_time_left < 0.0 and GameplayQuery.is_alive(zombie) \
			and zombie.animation_state == JackInTheBoxZombie.AnimationState.Pop:
		explode_time_left = explode_delay

func _explode(zombie: JackInTheBoxZombie) -> void:
	# 自爆不会经过生命组件的普通死亡流程，因此由该行为在结算前同步实体生命周期。
	(Component.require_comp(zombie, HealthComponent) as HealthComponent).current_health = 0
	var position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var board := (get_parent() as Entity).context as Board
	var marker_offset := zombie.jack_explode_marker.global_position - zombie.global_position
	var explosion_origin := position_comp.position_3d + board.coord_2d_to_3d_in_xoz(marker_offset)
	exploding.emit(explosion_origin)
	var shape := SphereShape3D.new()
	shape.radius = explosion_radius
	var hit_targets: Dictionary[Character, bool] = {}
	for geometry_comp in board.intersect(shape, explosion_origin):
		var target := geometry_comp.get_parent() as Character
		if target == null or target == zombie or hit_targets.has(target) or not GameplayQuery.is_alive(target):
			continue
		if target.faction == zombie.faction:
			continue
		var health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
		if health_comp:
			hit_targets[target] = true
			health_comp.take_damage(attack_damage, {"source": zombie, "damage_type": &"ash"})
	Global.audio_manager.play_sfx(&"explosion")
	var effect := Global.entity_registry.create(&"jack_explode") as Node2D
	board.add_effect(effect, zombie.jack_explode_marker.global_position)
	board.camera.shake(Vector2(4, -6), 0.12)
	zombie.queue_free()
