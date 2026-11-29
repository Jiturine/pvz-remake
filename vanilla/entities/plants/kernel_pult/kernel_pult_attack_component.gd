class_name KernelPultAttackComponent extends LobbedPlantAttackComponent
## 玉米投手：普通玉米与黄油共用投射调度，黄油另有伤害配置。

## 黄油命中造成的伤害；普通玉米使用 attack_damage。
var butter_damage := 40

var throw_butter := false

func initialize(data: Dictionary) -> void:
    attack_cd_range = Vector2(2.86, 3.0)
    minimum_lob_distance = 40.0 / 80.0
    projectile_id = &"kernel"
    attack_damage = 20
    super.initialize(data)
    butter_damage = data.get("butter_damage", 40)

func _prepare_shot() -> void:
    # Plant.cpp 使用 Rand(4) == 0，每次攻击独立拥有 25% 的黄油概率。
    throw_butter = randi_range(0, 3) == 0
    (get_parent() as KernelPult).set_loaded_projectile(throw_butter)

func _projectile_entity_id() -> StringName:
    return &"butter" if throw_butter else projectile_id

func _projectile_damage() -> int:
    return butter_damage if throw_butter else attack_damage

func _projectile_marker() -> Marker2D:
    var plant := get_parent() as KernelPult
    return plant.butter_marker if throw_butter else plant.kernel_marker

func save() -> Dictionary:
    var data := super.save()
    data["butter_damage"] = butter_damage
    data["throw_butter"] = throw_butter
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    throw_butter = data.get("throw_butter", false)
    # 等本体恢复动画状态后再显示弹药，待机时不沿用上一发的黄油选择。
    add_post_restore(func(_context: RestoreContext) -> void:
        var plant := get_parent() as KernelPult
        plant.set_loaded_projectile(throw_butter and plant.animation_state == KernelPult.AnimationState.Shooting)
    )
