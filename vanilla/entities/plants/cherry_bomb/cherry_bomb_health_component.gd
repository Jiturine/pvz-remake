class_name CherryBombHealthComponent extends PlantHealthComponent
## 樱桃炸弹的生命组件。


## 清醒的樱桃炸弹在引信期间不会受到僵尸啃咬伤害。
func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    if info.get("damage_type", &"normal") == &"eat":
        return {}
    return super.take_damage(damage, info)


## 被碾压时立即触发樱桃炸弹的爆炸能力。
func squish(_source: Node = null) -> void:
    var bomb_comp := Component.require_comp(get_parent(), CherryBombComponent) as CherryBombComponent
    bomb_comp.explode_immediately()
