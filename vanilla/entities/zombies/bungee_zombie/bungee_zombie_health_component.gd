class_name BungeeZombieHealthComponent extends HealthComponent
## 蹦极没有步行死亡或碾压动画；离场时由其空降组件清理运送目标及标记。

func take_damage(damage: int, info: Dictionary = {}) -> Dictionary:
    var gameplay_comp := Component.require_comp(get_parent(), BungeeZombieComponent) as BungeeZombieComponent
    if gameplay_comp.phase not in [BungeeZombieComponent.Phase.Wait, BungeeZombieComponent.Phase.Grab]:
        return {}
    return super.take_damage(damage, info)

func die() -> void:
    current_health = 0
    var zombie := get_parent() as BungeeZombie
    if zombie.is_queued_for_deletion():
        return
    zombie.exit_context()
    zombie.queue_free()

func be_mowed() -> void:
    if current_health <= 0:
        return
    current_health = 0
    die()
    health_changed.emit()
