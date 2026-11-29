class_name NewspaperZombieComponent extends Component
## 读报僵尸的报纸掉落后的喘气阶段与狂暴状态的功能组件。

enum Phase {
	READING,
	GASP,
	MAD
}

## 狂暴后的基础移动速度范围（格/秒）
var mad_speed_range := Vector2(0.89, 0.91) * 47.0 / 80.0

## 当前读报、喘气或狂暴阶段。
var phase := Phase.READING

func _ready() -> void:
	(get_parent() as NewspaperZombie).gasp_animation_end.connect(_on_gasp_animation_end)

func initialize(data: Dictionary) -> void:
	mad_speed_range = data.get("mad_speed_range", mad_speed_range)

func save() -> Dictionary:
	return {
		"mad_speed_range": mad_speed_range,
		"phase": phase,
	}

func restore(data: Dictionary) -> void:
	mad_speed_range = data["mad_speed_range"]
	phase = data.get("phase", Phase.READING)
	add_post_restore(func(_context: RestoreContext) -> void:
		var movement_comp := Component.require_comp(get_parent(), NewspaperZombieMovementComponent) as NewspaperZombieMovementComponent
		movement_comp.set_blocked(&"newspaper_gasp", phase == Phase.GASP)
	)

## 报纸被打掉后开始喘气；死亡、碾压及已失去报纸时不重复触发
func begin_gasp() -> void:
	var zombie := get_parent() as NewspaperZombie
	if not GameplayQuery.is_alive(zombie) or zombie.is_mowed or phase != Phase.READING:
		return
	(Component.require_comp(zombie, NewspaperZombieAttackComponent) as NewspaperZombieAttackComponent).finish_garlic_reaction()
	phase = Phase.GASP
	var movement_comp := Component.require_comp(get_parent(), NewspaperZombieMovementComponent) as NewspaperZombieMovementComponent
	movement_comp.set_blocked(&"newspaper_gasp", true)
	zombie.show_gasp()

func _on_gasp_animation_end() -> void:
	var zombie := get_parent() as NewspaperZombie
	if phase != Phase.GASP or not GameplayQuery.is_alive(zombie) or zombie.is_mowed:
		return
	phase = Phase.MAD
	zombie.show_mad()
	if not zombie.is_restoring and not zombie.has_tag(&"headless") and (zombie.context as Board).get_entities(&"zombie").size() <= 10:
		Global.audio_manager.play_sfx(&"newspaper_rarrgh")
	var movement_comp := Component.require_comp(get_parent(), NewspaperZombieMovementComponent) as NewspaperZombieMovementComponent
	movement_comp.speed = randf_range(mad_speed_range.x, mad_speed_range.y)
	movement_comp.set_blocked(&"newspaper_gasp", false)
