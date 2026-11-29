class_name BobsledHealthComponent extends HealthComponent
## 雪橇的独立耐久；打坏触发下车

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if damage <= 0 or current_health <= 0:
		return {}
	var team_comp := Component.require_comp(get_parent(), BobsledTeamComponent) as BobsledTeamComponent
	if damage >= current_health and info.get("damage_type", &"normal") == &"ash":
		current_health = 0
		health_changed.emit()
		team_comp.destroy_team(true)
		return {"hit_layer": &"body"}
	current_health = maxi(current_health - damage, 0)
	_on_health_changed(info)
	health_changed.emit()
	return {"hit_layer": &"body"}

func die() -> void:
	current_health = 0
	(Component.require_comp(get_parent(), BobsledTeamComponent) as BobsledTeamComponent).start_crash()

## 碾压与推车直接移除仍在编组中的整队，不把它当成普通耐久耗尽。
func squish(_source: Node = null) -> void:
	be_mowed()

func be_mowed() -> void:
	current_health = 0
	health_changed.emit()
	(Component.require_comp(get_parent(), BobsledTeamComponent) as BobsledTeamComponent).destroy_team()

func _on_health_changed(info: Dictionary = {}) -> void:
	if current_health == 0 and info.get("corpse_mode", &"normal") == &"remove":
		(Component.require_comp(get_parent(), BobsledTeamComponent) as BobsledTeamComponent).destroy_team()
	elif current_health == 0:
		die()
