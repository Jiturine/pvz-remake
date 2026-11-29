class_name Projectile extends Entity
## 弹射物 (子弹) 基类

## 伤害
var damage: int

## 子弹所属阵营
var faction: Character.Faction

func hit_ground() -> void:
	queue_free()

func save() -> Dictionary:
	var data := super.save()
	data["damage"] = damage
	data["faction"] = faction
	return data

func restore(data: Dictionary):
	super.restore(data)
	damage = data.get("damage", damage)
	faction = data.get("faction", faction)
