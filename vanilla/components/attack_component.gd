@abstract class_name AttackComponent extends Component
## 攻击组件基类，只提供攻击伤害定义

## 攻击伤害
var attack_damage: int = 0

func initialize(data: Dictionary) -> void:
	attack_damage = data.get("attack_damage", attack_damage)

func save() -> Dictionary:
	return {
		"attack_damage": attack_damage
	}

func restore(data: Dictionary):
	attack_damage = data["attack_damage"]
