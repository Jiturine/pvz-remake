class_name HealthComponent extends Component
## 所有生命组件基类

## 最大生命值
var max_health: int = 0

## 当前生命值
var current_health: int = 0:
	set(value):
		var depleted := current_health > 0 and value <= 0
		current_health = value
		var entity := get_parent() as Entity
		if depleted and (entity == null or not entity.is_restoring):
			health_depleted.emit()

var damage_highlight_timer: float

var damage_highlight_time: float = 0.25

## 每次实际生命值变化后发出；关卡掉落、界面等旁观系统可据此读取最新总生命值。
signal health_changed

## 生命值从正数变为零或负数时触发；重复归零与读档恢复不触发。
signal health_depleted

func _process(delta: float):
	if damage_highlight_timer > 0:
		damage_highlight_timer -= delta
	damage_highlight_timer = max(0, damage_highlight_timer)
	var character := get_parent() as Character
	assert(character != null, "HealthComponent 必须是 Character 的子节点。")
	var highlight := Color.WHITE.lerp(Color(1.5, 1.5, 1.5, 1), damage_highlight_timer / damage_highlight_time)
	character.body.set_blend_multiply("damage_highlight", highlight)

func initialize(data: Dictionary) -> void:
	max_health = data.get("max_health", max_health)
	current_health = max_health

func save() -> Dictionary:
	return {
		"max_health": max_health,
		"current_health": current_health,
		"damage_highlight_timer": damage_highlight_timer,
	}

func restore(data: Dictionary):
	max_health = data["max_health"]
	current_health = data["current_health"]
	damage_highlight_timer = data.get("damage_highlight_timer", 0.0)

## info 为攻击属性信息
## 交互处理状态通过返回字典传出。缺省 hit_layer 为 none、damaged_armor 为 null、attack_consumed 为 false。
## attack_consumed 表示受击方已接管整次交互，攻击方应跳过后续默认处理。
func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
	if damage == 0 or current_health <= 0:
		return {}
	damage_highlight_timer = damage_highlight_time

	current_health = max(0, current_health - damage)
	_on_health_changed(info)
	health_changed.emit()
	return {"hit_layer": &"body"}

## 直接击杀，跳过伤害、防具和受伤高亮；死亡方式仍由具体生命组件处理。
func kill(info: Dictionary = {}) -> void:
	if current_health <= 0:
		return
	current_health = 0
	_on_health_changed(info)
	health_changed.emit()

## 碾压，默认按死亡处理
func squish(_source: Node = null) -> void:
	if current_health <= 0:
		return
	die()
	health_changed.emit()

func get_current_total_health() -> int:
	return current_health

func is_alive() -> bool:
	return current_health > 0

## 是否处于仍有生命值的临终阶段；没有此阶段的角色默认返回 false。
func is_dying() -> bool:
	return false

func die():
	current_health = 0
	get_parent().queue_free()

## 本次伤害的上下文只沿调用链传递，不保存到组件状态中。
func _on_health_changed(_info: Dictionary = {}):
	if current_health == 0:
		die()
