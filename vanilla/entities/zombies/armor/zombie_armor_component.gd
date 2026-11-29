@abstract class_name ZombieArmorComponent extends Component
## 防具基类组件

## 防具最大生命值
var max_armor_health := 0

## 防具当前生命值
var current_armor_health := 0

## 防具的命中层，用于伤害结果和多层防具结算。
var armor_layer: StringName = &"armor"

func _ready() -> void:
	_apply_visual_state()

func initialize(data: Dictionary) -> void:
	armor_layer = data.get("armor_layer", armor_layer)
	max_armor_health = data.get("max_armor_health", max_armor_health)
	current_armor_health = max_armor_health

func save() -> Dictionary:
	return {
		"armor_layer": armor_layer,
		"max_armor_health": max_armor_health,
		"current_armor_health": current_armor_health,
	}

func restore(data: Dictionary) -> void:
	armor_layer = data.get("armor_layer", armor_layer)
	max_armor_health = data.get("max_armor_health", max_armor_health)
	current_armor_health = data.get("current_armor_health", max_armor_health)

## 防具能否挡住指定的伤害，[param _info] 为伤害信息
func can_absorb_damage(_info: Dictionary) -> bool:
	return current_armor_health > 0

## 防具吸收特定伤害，返回剩余的伤害值
func absorb_damage(damage: int, info: Dictionary) -> int:
	if current_armor_health <= 0 or damage <= 0:
		return damage
	var absorbed := mini(current_armor_health, damage)
	_trigger_damage_highlight()
	if absorbed == current_armor_health:
		remove_armor(info.get("corpse_mode", &"normal") != &"remove")
	else:
		current_armor_health -= absorbed
		_apply_visual_state()
	return damage - absorbed

## 卸除防具, 可控制是否生成掉落物
func remove_armor(spawn_drop := true) -> void:
	if current_armor_health <= 0:
		return
	current_armor_health = 0
	if spawn_drop:
		_spawn_drop_item()
	_apply_visual_state()

func _trigger_damage_highlight() -> void:
	var health_comp := Component.require_comp(get_parent(), HealthComponent) as HealthComponent
	health_comp.damage_highlight_timer = health_comp.damage_highlight_time

## 具体防具自行创建掉落物
func _spawn_drop_item() -> void:
	pass

## 入树、承伤或卸除时刷新外观
@abstract func _apply_visual_state() -> void
