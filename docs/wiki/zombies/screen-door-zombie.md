# 铁栅门僵尸

铁栅门僵尸携带一扇前置盾牌。`ScreenDoorShieldComponent` 保存门的耐久和破损外观，`ArmorMagnetizableComponent` 允许磁力菇吸走门；移动、啃食和本体生命沿用普通僵尸组件。

## 正面防护

可被盾牌拦截的攻击先扣除铁栅门耐久。具备穿盾效果的攻击可绕过这层盾牌命中本体。门被击毁或吸走后，僵尸继续普通行走与啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ScreenDoorShieldComponent` | `max_armor_health` | 1100 | 铁栅门耐久。 |
| `NormalZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
| `NormalZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
