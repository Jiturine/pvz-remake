class_name DoomShroomHealthComponent extends PlantHealthComponent
## 毁灭菇的生命组件
##
## 清醒并等待引爆的毁灭菇不会受到僵尸啃咬伤害；白天休眠时仍可被正常啃食


func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    var doom_shroom := get_parent() as DoomShroom
    if info.get("damage_type", &"normal") == &"eat" and not doom_shroom.is_sleeping:
        return {}
    return super.take_damage(damage, info)
