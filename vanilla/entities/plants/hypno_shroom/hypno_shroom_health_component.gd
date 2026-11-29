class_name HypnoShroomHealthComponent extends PlantHealthComponent
## 魅惑菇的生命组件。
##
## 清醒的魅惑菇受到僵尸啃咬时魅惑攻击来源并立即被消耗；休眠时按照普通
## 植物结算伤害。反制规则由受伤方处理，使僵尸啃咬组件无需识别具体植物。

const PARTICLE_OFFSET := Vector2(0.0, -50.0)


func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    var mushroom := get_parent() as HypnoShroom
    var source := info.get("source") as Node
    if info.get("damage_type", &"normal") != &"eat" \
            or not source is Zombie or mushroom.is_sleeping:
        return super.take_damage(damage, info)

    var zombie := source as Zombie
    var statuses_comp := Component.require_comp(zombie, StatusComponent) as StatusComponent
    var application := {"source": mushroom}
    statuses_comp.apply_status(&"vanilla:mind_controlled", application)
    _spawn_mind_control_particle(zombie)
    Global.audio_manager.play_sfx(&"mindcontrolled")
    Global.audio_manager.play_sfx(&"floop")

    # 魅惑发生后整株被消耗，不结算本次啃咬的固定伤害。
    # 通知攻击方本次交互已完整处理，避免随后再播放普通咀嚼和吞咽反馈。
    var result := super.take_damage(current_health, info)
    result["attack_consumed"] = true
    return result


func _spawn_mind_control_particle(zombie: Zombie) -> void:
    var board := (get_parent() as Entity).context as Board
    var particle := Global.entity_registry.create(&"mind_control") as MindControl
    board.add_effect(particle, zombie.global_position + PARTICLE_OFFSET)
