class_name SurvivalWaveRule extends WaveRule

var survival_config: SurvivalWaveRuleConfig:
	get:
		return rule_config as SurvivalWaveRuleConfig

var _picking_wave := -1
var _counts: Dictionary[StringName, int] = {}


func save() -> Dictionary:
	var data := super.save()
	data["stage"] = survival_config.stage
	return data


func restore(data: Dictionary) -> void:
	survival_config.stage = data.get("stage", survival_config.stage)
	super.restore(data)


func generate_waves() -> Array[Array]:
	_picking_wave = -1
	return super.generate_waves()


func _calculate_wave_power(wave: int) -> int:
	if survival_config.stage == 0:
		return super._calculate_wave_power(wave)
	return (survival_config.stage * config.wave_num + wave) * 2 / 5 + 1


func _pick_wave_zombie(remaining_power: int, wave: int) -> StringName:
	if wave != _picking_wave:
		_picking_wave = wave
		_counts.clear()
	var zombie_id := super._pick_wave_zombie(remaining_power, wave)
	if not zombie_id.is_empty():
		_counts[zombie_id] = int(_counts.get(zombie_id, 0)) + 1
	return zombie_id


func _get_candidate_weight(zombie_id: StringName, remaining_power: int, wave: int) -> int:
	var flags := survival_config.stage * config.wave_num / 10
	var definition := get_spawn_definition(zombie_id)
	var first_wave := definition.first_wave
	if survival_config.endless:
		if zombie_id == &"bungee_zombie" and not is_big_wave(wave):
			return 0
		var advance := int(lerpf(0, 15, clampf(float(flags - 18) / 32.0, 0, 1)))
		first_wave = maxi(1, first_wave - advance)
	if not _can_pick_candidate(definition.cost, first_wave, remaining_power, wave):
		return 0
	var weight_progress := clampf(float(flags - 10) / 40.0, 0, 1)
	if zombie_id in [&"gargantuar", &"zomboni"]:
		var limit := int(lerpf(2, 50, weight_progress))
		if int(_counts.get(zombie_id, 0)) >= limit:
			return 0
	if zombie_id in [&"normal_zombie", &"conehead_zombie"]:
		var divisor := 10.0 if zombie_id == &"normal_zombie" else 4.0
		return int(lerpf(definition.weight, definition.weight / divisor, weight_progress))
	return definition.weight


func _can_spawn_giants_on_top_row() -> bool:
	return true
