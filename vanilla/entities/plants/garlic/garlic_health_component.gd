class_name GarlicHealthComponent extends PlantHealthComponent
## 支持大蒜的三阶段贴图变化，严重破损时隐藏蒜叶。

## 大蒜是否已经进入轻微破损阶段
var has_cracked_1: bool = false

## 大蒜是否已经进入严重破损阶段
var has_cracked_2: bool = false

var crack_ratio_1 := 2.0 / 3.0

var crack_ratio_2 := 1.0 / 3.0


func save() -> Dictionary:
    var data := super.save()
    data["has_cracked_1"] = has_cracked_1
    data["has_cracked_2"] = has_cracked_2
    data["crack_ratio_1"] = crack_ratio_1
    data["crack_ratio_2"] = crack_ratio_2
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    has_cracked_1 = data.get("has_cracked_1", false)
    has_cracked_2 = data.get("has_cracked_2", false)
    crack_ratio_1 = data.get("crack_ratio_1", crack_ratio_1)
    crack_ratio_2 = data.get("crack_ratio_2", crack_ratio_2)

    var garlic := get_parent() as Garlic
    if has_cracked_2:
        garlic.crack_2()
    elif has_cracked_1:
        garlic.crack_1()


func initialize(data: Dictionary) -> void:
    super(data)
    crack_ratio_1 = data.get("crack_ratio_1", crack_ratio_1)
    crack_ratio_2 = data.get("crack_ratio_2", crack_ratio_2)


func _on_health_changed(_info: Dictionary = {}) -> void:
    super()
    if current_health <= 0:
        return
    if not has_cracked_1 and current_health < int(max_health * crack_ratio_1):
        (get_parent() as Garlic).crack_1()
        has_cracked_1 = true
    if not has_cracked_2 and current_health < int(max_health * crack_ratio_2):
        (get_parent() as Garlic).crack_2()
        has_cracked_2 = true
