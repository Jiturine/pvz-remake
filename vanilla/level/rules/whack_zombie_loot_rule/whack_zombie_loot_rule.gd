class_name WhackZombieLootRule extends ZombieLootRule
## 锤僵尸关卡掉落阳光或钱币的规则

const ZOMBIE_VALUES: Dictionary[StringName, int] = {
	&"normal_zombie": 1,
	&"conehead_zombie": 2,
	&"buckethead_zombie": 4,
}


func process_whack(zombie: Zombie, rng: RandomNumberGenerator) -> void:
	if not _claim_death(zombie):
		return
	var health_comp := Component.require_comp(zombie, HealthComponent) as HealthComponent
	var value := _get_drop_factor(zombie, health_comp)
	var hit := rng.randi_range(0, 29999)
	var sun := level.economy.current_sun
	var maximum := 2800 if sun > 500 else 3100 if sun > 350 else 3700 if sun > 200 else 5000
	if hit < 2500 * value or hit > maximum * value:
		_drop_loot(zombie, health_comp)
		return
	Global.audio_manager.play_sfx(&"spawn_sun")
	for offset_x in [-20.0, -40.0, -60.0]:
		var dropped := Global.entity_registry.create(&"sun", &"classic") as Sun
		if dropped == null:
			continue
		dropped.sun_value = 25
		level.board.add_entity(dropped)
		(Component.require_comp(dropped, SunMovementComponent) as SunMovementComponent).create_from_plant(
			zombie.global_position + Vector2(offset_x, -45.0)
		)

func _get_drop_factor(zombie: Zombie, _health_comp: HealthComponent) -> int:
	return ZOMBIE_VALUES.get(zombie.entity_id, 1)

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	if battle.economy == null:
		errors.append("缺少 economy 机制。")
	return errors
