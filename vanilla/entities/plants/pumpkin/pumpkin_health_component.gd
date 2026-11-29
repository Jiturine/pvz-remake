class_name PumpkinHealthComponent extends PlantHealthComponent
## 支持南瓜头的三阶段贴图变化，以及被啃食时僵直的特殊血量组件

## 南瓜头是否已经进入轻微破损阶段
var has_cracked_1: bool = false

## 南瓜头是否已经进入严重破损阶段
var has_cracked_2: bool = false


func save() -> Dictionary:
    var data := super.save()
    data["has_cracked_1"] = has_cracked_1
    data["has_cracked_2"] = has_cracked_2
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    has_cracked_1 = data.get("has_cracked_1", false)
    has_cracked_2 = data.get("has_cracked_2", false)

    var pumpkin := get_parent() as Pumpkin
    if has_cracked_2:
        pumpkin.crack_2()
    elif has_cracked_1:
        pumpkin.crack_1()


func _on_health_changed(_info: Dictionary = {}):
    super()
    if ((not has_cracked_1) and current_health < int(max_health * 2.0 / 3.0)):
        var pumpkin := get_parent() as Pumpkin
        pumpkin.crack_1()
        has_cracked_1 = true
    if ((not has_cracked_2) and current_health < int(max_health / 3.0)):
        var pumpkin := get_parent() as Pumpkin
        pumpkin.crack_2()
        has_cracked_2 = true
    if current_health == 0:
        die()
