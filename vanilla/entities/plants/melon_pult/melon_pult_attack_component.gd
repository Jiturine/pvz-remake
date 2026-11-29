class_name MelonPultAttackComponent extends LobbedPlantAttackComponent
## 西瓜投手的攻击组件。

func initialize(data: Dictionary) -> void:
    attack_cd_range = Vector2(2.86, 3.0)
    minimum_lob_distance = 40.0 / 80.0
    projectile_id = &"melon"
    attack_damage = 80
    super.initialize(data)
