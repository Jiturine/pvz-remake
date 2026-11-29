class_name LittleZombieLootRule extends ZombieLootRule
## 小僵尸大麻烦中有3/4概率跳过普通掉落

func _drop_loot(zombie: Zombie, health_comp: HealthComponent) -> void:
	if randi_range(0, 3) == 0:
		super._drop_loot(zombie, health_comp)
