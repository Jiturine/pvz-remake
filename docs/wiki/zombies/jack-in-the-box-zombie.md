# 小丑僵尸

小丑僵尸边前进边等待随机开箱时机。`JackInTheBoxZombieMovementComponent` 管行走，`JackInTheBoxZombieComponent` 管开箱倒计时与爆炸，`JackInTheBoxZombieHealthComponent` 管本体生命。

## 开箱爆炸

倒计时结束后小丑进入开箱动作，开箱动画结束后再等待爆炸延迟并自爆。爆炸对同一球形范围内的敌方角色结算灰烬伤害，因此被魅惑的小丑也能炸到普通僵尸。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `JackInTheBoxZombieComponent` | `explode_delay` | 0.564 秒 | 开箱动画结束后至爆炸的延迟。 |
| `JackInTheBoxZombieComponent` | `explosion_radius` | 115/80 格 | 敌方植物和僵尸共用的球形爆炸半径。 |
| `JackInTheBoxZombieComponent` | `attack_damage` | 1800 | 对敌方角色造成的灰烬伤害。 |
| `JackInTheBoxZombieHealthComponent` | `max_health` | 500 | 本体最大生命值。 |
