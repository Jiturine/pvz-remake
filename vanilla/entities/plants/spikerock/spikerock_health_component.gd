class_name SpikerockHealthComponent extends PlantHealthComponent
## 钢地刺的生命、碾压损伤与大尖刺阶段显示。

## 碾压受到的伤害
var squish_damage := 50

## 被碾压后的反击伤害
var smash_retaliation_damage := 20


func initialize(data: Dictionary) -> void:
	super.initialize(data)
	squish_damage = data.get("squish_damage", squish_damage)
	smash_retaliation_damage = data.get("smash_retaliation_damage", smash_retaliation_damage)


func save() -> Dictionary:
	var data := super.save()
	data["squish_damage"] = squish_damage
	data["smash_retaliation_damage"] = smash_retaliation_damage
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	squish_damage = data["squish_damage"]
	smash_retaliation_damage = data["smash_retaliation_damage"]
	add_post_restore(func(_context: RestoreContext) -> void: _apply_damage_stage())


## 碾压消耗生命，仍按伤害阶段更新尖刺外观。
func squish(source: Node = null) -> void:
	if not is_alive():
		return
	take_damage(squish_damage, {"source": source, "damage_type": &"squish"})
	var health_comp := Component.get_comp(source, HealthComponent) as HealthComponent if source != null else null
	if health_comp:
		health_comp.take_damage(smash_retaliation_damage, {"source": get_parent()})


func _on_health_changed(_info: Dictionary = {}) -> void:
	_apply_damage_stage()
	if current_health == 0:
		Global.audio_manager.play_sfx(&"chomp")
	super._on_health_changed(_info)


func _apply_damage_stage() -> void:
	var plant := get_parent() as Spikerock
	if plant == null:
		return
	plant.damage_spike_three.visible = current_health > 300
	plant.damage_spike_two.visible = current_health > 150
