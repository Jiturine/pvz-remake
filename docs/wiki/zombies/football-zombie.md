# 橄榄球僵尸

橄榄球僵尸快速前进，头盔提供额外防护。`FootballZombieMovementComponent` 管行走，`FootballHelmetArmorComponent` 管头盔耐久，`ArmorMagnetizableComponent` 使头盔可被磁力菇吸走。

## 冲锋与防具

头盔先承受进入防具层的伤害，耐久耗尽后掉落。失去头盔后仍由 `FootballZombieHealthComponent` 承受伤害；遇到植物时由啃食组件停步并攻击。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `FootballHelmetArmorComponent` | `max_armor_health` | 1400 | 头盔耐久。 |
| `FootballZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
| `FootballZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
