class_name ZombossStatusComponent extends ZombieStatusComponent
## 僵王特殊的状态组件

func can_apply_status(status_id: StringName) -> bool:
	var boss := get_parent() as Zomboss
	if status_id == &"vanilla:buttered":
		return false
	if status_id in [&"vanilla:chilled", &"vanilla:frozen"] and not (Component.require_comp(boss, ZombossComponent) as ZombossComponent).is_head_exposed():
		return false
	return super.can_apply_status(status_id)

func _apply_status_effect(instance: StatusInstance) -> void:
	var status_id := instance.status_id
	var boss := get_parent() as Zomboss
	match status_id:
		&"vanilla:chilled":
			boss.set_animation_timescale_modifier(instance.effect_id, (instance as ChilledStatus).get_animation_timescale())
			boss.set_chilled_visual(true)
		&"vanilla:frozen":
			boss.set_animation_timescale_modifier(instance.effect_id, 0.0)
			boss.set_chilled_visual(true)
		_:
			super._apply_status_effect(instance)

func _remove_status_effect(instance: StatusInstance) -> void:
	var status_id := instance.status_id
	var boss := get_parent() as Zomboss
	match status_id:
		&"vanilla:chilled":
			boss.remove_animation_timescale_modifier(instance.effect_id)
			boss.set_chilled_visual(has_status(&"vanilla:frozen"))
		&"vanilla:frozen":
			boss.remove_animation_timescale_modifier(instance.effect_id)
			boss.set_chilled_visual(has_status(&"vanilla:chilled"))
		_:
			super._remove_status_effect(instance)

func _update_status_effect(instance: StatusInstance, info: Dictionary) -> void:
	if instance.status_id == &"vanilla:chilled":
		_apply_status_effect(instance)
	else:
		super._update_status_effect(instance, info)
