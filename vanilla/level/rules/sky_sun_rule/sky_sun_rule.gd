class_name SkySunRule extends LawnBattleRule
## 天降阳光规则

signal sun_spawned(sun: Sun)

var config: SkySunRuleConfig:
	get:
		return rule_config as SkySunRuleConfig
var current_countdown := 0.0
var total_spawned_count := 0



func initialize() -> void:
	current_countdown = config.countdown_base + randf_range(0.0, config.countdown_range)

func save() -> Dictionary:
	return {
		"current_countdown": current_countdown,
		"total_spawned_count": total_spawned_count,
	}

func restore(data: Dictionary) -> void:
	current_countdown = data.get("current_countdown", config.countdown_base)
	total_spawned_count = data.get("total_spawned_count", 0)

func start() -> void:
	level.add_battle_process_handler(_update)


func stop() -> void:
	level.remove_battle_process_handler(_update)

func _update(delta: float) -> void:
	current_countdown -= delta
	if current_countdown >= 0.0:
		return
	var sun := Global.entity_registry.create("sun", "classic") as Sun
	if sun == null:
		return
	sun.sun_value = 25
	var movement_comp := Component.require_comp(sun, SunMovementComponent) as SunMovementComponent
	movement_comp.create_from_sky()
	level.board.add_entity(sun)
	total_spawned_count += 1
	var base_interval := config.countdown_base + total_spawned_count * config.countdown_increasement
	current_countdown = minf(config.countdown_max, base_interval) \
		+ randf_range(0.0, config.countdown_range)
	sun_spawned.emit(sun)

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	if not settings is SkySunRuleConfig:
		errors.append("需要 SkySunRuleConfig 配置。")
	if battle.economy == null:
		errors.append("缺少 economy 机制。")
	if settings is SkySunRuleConfig and (settings.countdown_base < 0.0 or settings.countdown_range < 0.0 \
			or not is_finite(settings.countdown_increasement) or settings.countdown_increasement < 0.0 \
			or settings.countdown_max <= 0.0):
		errors.append("天降阳光间隔必须非负且最大间隔必须大于零。")
	return errors
