class_name ZombossHealthComponent extends HealthComponent
## 僵王的生命组件

## 死亡演出结束。
signal defeated

## 特殊关卡可保留白旗演出；普通关卡停留五秒后用一秒淡出。
var keep_corpse := false
var corpse_time_left := -1.0
var _death_finished := false

func _ready() -> void:
	var boss := get_parent() as Zomboss
	boss.set_damage_stage(get_damage_stage())
	boss.death_finished.connect(_finish_death)

func _process(delta: float) -> void:
	super._process(delta)
	if not keep_corpse:
		corpse_time_left = ZombieDeathEffects.update_corpse(get_parent() as Zomboss, corpse_time_left, delta, 1.0)

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	keep_corpse = data.get("keep_corpse", false)

func save() -> Dictionary:
	var data := super.save()
	data["keep_corpse"] = keep_corpse
	data["corpse_time_left"] = corpse_time_left
	data["death_finished"] = _death_finished
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	keep_corpse = data.get("keep_corpse", false)
	corpse_time_left = data.get("corpse_time_left", -1.0)
	_death_finished = data.get("death_finished", false)
	if _death_finished and not keep_corpse and corpse_time_left <= 1.0:
		(get_parent() as Zomboss).modulate.a = maxf(corpse_time_left, 0.0)

## 只有头部暴露期间可以受伤；死亡不转成普通灰烬或压扁尸体。
func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	var boss := get_parent() as Zomboss
	if current_health <= 0 or not (Component.require_comp(boss, ZombossComponent) as ZombossComponent).is_head_exposed():
		return {}
	var old_health := current_health
	if damage > 0:
		Global.audio_manager.play_sfx(&"shield_hit")
	var result := super.take_damage(damage, info)
	if old_health >= max_health / 10 and current_health < max_health / 10:
		Global.audio_manager.play_sfx(&"explosion")
	if damage > 0 and current_health > 0:
		boss.show_damage_visual()
	return result

## 僵王不受普通小推车、窝瓜等压扁契约影响。
func squish(_source: Node = null) -> void:
	pass

## 小推车不能摧毁机甲。
func be_mowed() -> void:
	pass

## 生命耗尽后由机甲死亡动画事件结束战斗，不立即删除实体。
func die() -> void:
	current_health = 0
	var boss := get_parent() as Zomboss
	if boss.animation_state == Zomboss.AnimationState.Death:
		return
	boss.start_death_visual()
	(Component.require_comp(boss, GeometryComponent) as GeometryComponent).disable()

## 返回损伤阶段；动作决策和损伤贴图共用同一组生命阈值。
func get_damage_stage() -> int:
	if current_health < max_health / 2:
		return 2
	return 1 if current_health < max_health * 4 / 5 else 0

func _on_health_changed(_info: Dictionary = {}) -> void:
	var boss := get_parent() as Zomboss
	boss.set_damage_stage(get_damage_stage())
	if current_health > 0:
		boss.set_damage_smoke_count(3 if current_health < max_health / 10 else 2 if get_damage_stage() == 2 else 0)
	if current_health == 0:
		die()

func _finish_death() -> void:
	var boss := get_parent() as Zomboss
	if _death_finished or current_health > 0 or boss.animation_state != Zomboss.AnimationState.Death or boss.is_queued_for_deletion():
		return
	_death_finished = true
	corpse_time_left = 6.0
	defeated.emit()
