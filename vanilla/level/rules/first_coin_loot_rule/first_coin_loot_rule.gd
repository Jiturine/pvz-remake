class_name FirstCoinLootRule extends ZombieLootRule
## 保证一次银币掉落的机制

var _dropped_first_coin := false

func save() -> Dictionary:
	var data := super.save()
	data["dropped_first_coin"] = _dropped_first_coin
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	_dropped_first_coin = data.get("dropped_first_coin", false)

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	var waves := battle.get_rule(&"vanilla:waves") as WaveRule
	if waves == null:
		errors.append("缺少波次规则。")
	return errors

func _select_coin(zombie: Zombie, health_comp: HealthComponent) -> StringName:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	if not _dropped_first_coin and waves.current_wave >= 5:
		_dropped_first_coin = true
		return &"coin_silver"
	return super._select_coin(zombie, health_comp)
