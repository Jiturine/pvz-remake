class_name FlowerPotHealthComponent extends PlantHealthComponent
## 花盆独特的生命组件，种下后短时间忽略伤害

## 无敌时间
var invulnerable_time := 1.0

var invulnerable_time_left := invulnerable_time


func _process(delta: float) -> void:
    super._process(delta)
    if squished_time_left >= 0.0:
        return
    if enabled and (get_parent() as Plant).placed:
        invulnerable_time_left = maxf(invulnerable_time_left - delta, 0.0)


func save() -> Dictionary:
    var data := super.save()
    data["invulnerable_time"] = invulnerable_time
    data["invulnerable_time_left"] = invulnerable_time_left
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    invulnerable_time = data.get("invulnerable_time", invulnerable_time)
    invulnerable_time_left = data.get("invulnerable_time_left", 0.0)


func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    if invulnerable_time_left > 0.0:
        return {}
    return super.take_damage(damage, info)


func initialize(data: Dictionary) -> void:
    super.initialize(data)
    invulnerable_time = data.get("invulnerable_time", invulnerable_time)
    invulnerable_time_left = invulnerable_time
