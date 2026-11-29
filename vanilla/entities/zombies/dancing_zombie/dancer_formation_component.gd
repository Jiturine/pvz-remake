@abstract class_name DancerFormationComponent extends Component
## 舞团成员共用的查询接口基类

var song_started := false

func _ready() -> void:
	Global.audio_manager.bind_sfx(self, &"dancer", func() -> bool:
		var zombie := get_parent() as Zombie
		return song_started and zombie.placed and not zombie.is_restoring and zombie.context is Board and GameplayQuery.is_alive(zombie) and not zombie.has_tag(&"headless")
	, false)
	var health_comp := Component.require_comp(get_parent(), DancerHealthComponent) as DancerHealthComponent
	health_comp.death_started.connect(_on_death_started)

## 默认允许啃咬；舞王的召唤阶段由自己的组件限制。
func can_attack_target(_target: Character) -> bool:
	return true

## 返回所在舞团是否有成员啃咬或被阻塞移动。
@abstract func is_group_blocked() -> bool

## 返回所在舞团是否有存活成员处于寒冷状
@abstract func is_group_chilled() -> bool

## 生命组件通知死亡后，由具体舞团成员处理离队
@abstract func _on_death_started() -> void

# 只共享速度，不施加队友的寒冷状态或染色；自身寒冷不重复叠加减速
func _update_shared_chill() -> void:
	var zombie := get_parent() as Zombie
	if is_group_chilled() and not _has_chill(zombie) and GameplayQuery.is_alive(zombie):
		zombie.set_animation_timescale_modifier(&"dancer_group_chill", ChilledStatus.ANIMATION_TIMESCALE)
	else:
		zombie.remove_animation_timescale_modifier(&"dancer_group_chill")

func _has_chill(zombie: Zombie) -> bool:
	return GameplayQuery.is_alive(zombie) and (Component.require_comp(zombie, StatusComponent) as StatusComponent).has_status(&"vanilla:chilled")

func _movement_is_blocked(zombie: Zombie) -> bool:
	var movement_comp := Component.require_comp(zombie, DancerMovementComponent) as DancerMovementComponent
	return not movement_comp.enabled

func _position(zombie: Zombie) -> Position3DComponent:
	return Component.require_comp(zombie, Position3DComponent) as Position3DComponent
