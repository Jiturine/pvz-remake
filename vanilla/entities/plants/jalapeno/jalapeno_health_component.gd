class_name JalapenoHealthComponent extends PlantHealthComponent
## 火爆辣椒的生命组件。
##
## 火爆辣椒从种下到引爆都不会受到僵尸啃咬伤害。


func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    if info.get("damage_type", &"normal") == &"eat":
        return {}
    return super.take_damage(damage, info)


## 被碾压时立即触发火爆辣椒的爆炸能力。
func squish(_source: Node = null) -> void:
    var behavior_comp := Component.require_comp(get_parent(), JalapenoComponent) as JalapenoComponent
    behavior_comp.explode_immediately()
