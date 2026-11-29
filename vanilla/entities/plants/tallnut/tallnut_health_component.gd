class_name TallnutHealthComponent extends PlantHealthComponent
## 支持高坚果的三阶段贴图变化，以及被啃食时僵直的特殊血量组件
## 严重破损后还会停用眨眼。

## 高坚果是否已经进入轻微破损阶段
var has_cracked_1: bool = false

## 高坚果是否已经进入严重破损阶段
var has_cracked_2: bool = false

var crack_ratio_1 := 2.0 / 3.0

var crack_ratio_2 := 1.0 / 3.0

var _recently_eaten_countdown: float = 0


func _process(delta: float):
    super._process(delta)
    if squished_time_left >= 0.0:
        return
    if _recently_eaten_countdown > 0:
        _recently_eaten_countdown = maxf(_recently_eaten_countdown - delta, 0.0)
        if _recently_eaten_countdown <= 0.0:
            var tallnut := get_parent() as Tallnut
            tallnut.recover_idle_animation()


func save() -> Dictionary:
    var data := super.save()
    data["_recently_eaten_countdown"] = _recently_eaten_countdown
    data["has_cracked_1"] = has_cracked_1
    data["has_cracked_2"] = has_cracked_2
    data["crack_ratio_1"] = crack_ratio_1
    data["crack_ratio_2"] = crack_ratio_2
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    _recently_eaten_countdown = maxf(data.get("_recently_eaten_countdown", 0.0), 0.0)
    has_cracked_1 = data.get("has_cracked_1", false)
    has_cracked_2 = data.get("has_cracked_2", false)
    crack_ratio_1 = data.get("crack_ratio_1", crack_ratio_1)
    crack_ratio_2 = data.get("crack_ratio_2", crack_ratio_2)

    add_post_restore(func(_context: RestoreContext) -> void:
        var tallnut := get_parent() as Tallnut
        if has_cracked_2:
            tallnut.crack_2()
            _stop_blinking()
        elif has_cracked_1:
            tallnut.crack_1()
        if _recently_eaten_countdown > 0.0:
            tallnut.stop_idle_animation()
        else:
            tallnut.recover_idle_animation()
    )


func initialize(data: Dictionary) -> void:
    super(data)
    crack_ratio_1 = data.get("crack_ratio_1", crack_ratio_1)
    crack_ratio_2 = data.get("crack_ratio_2", crack_ratio_2)


func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    var result := super.take_damage(damage, info)
    var source := info.get("source") as Node
    if source is Zombie:
        _recently_eaten_countdown = 1
        var tallnut := get_parent() as Tallnut
        tallnut.stop_idle_animation()
    return result


func _on_health_changed(_info: Dictionary = {}):
    var board := (get_parent() as Entity).context as Board
    super()
    if ((not has_cracked_1) and current_health < int(max_health * crack_ratio_1)):
        var tallnut := get_parent() as Tallnut
        tallnut.crack_1()
        var wallnut_eat_large := Global.entity_registry.create("wallnut_eat_large") as WallnutEatLarge
        board.add_effect(wallnut_eat_large, tallnut.eat_large_particle_position.global_position)
        has_cracked_1 = true
    if ((not has_cracked_2) and current_health < int(max_health * crack_ratio_2)):
        var tallnut := get_parent() as Tallnut
        tallnut.crack_2()
        _stop_blinking()
        var wallnut_eat_large := Global.entity_registry.create("wallnut_eat_large") as WallnutEatLarge
        board.add_effect(wallnut_eat_large, tallnut.eat_large_particle_position.global_position)
        has_cracked_2 = true


# 最终裂纹贴图不再叠加眨眼，组件停用状态也随存档恢复。
func _stop_blinking() -> void:
    var blink_comp := Component.get_comp(get_parent(), BlinkComponent) as BlinkComponent
    if blink_comp:
        blink_comp.set_blocked(&"tallnut_cracked", true)
