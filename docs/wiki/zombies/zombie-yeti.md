# 雪人僵尸

雪人僵尸进入场地后会改变行进方向并逃离。`ZombieYetiMovementComponent` 控制行走、转身和离场，`ZombieYetiHealthComponent` 管生命；击败时由生命组件触发钻石掉落，默认掉落四颗。

## 撤离

雪人先向防线移动，满足撤离条件后转身朝场外行进。玩家需要在它离场前击败它；死亡掉落与自然逃脱分别处理。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ZombieYetiMovementComponent` | `escape_time_range` | 15～20 秒 | 开始撤离前的随机等待时间。 |
| `ZombieYetiHealthComponent` | `max_health` | 1350 | 雪人最大生命值。 |
| `ZombieYetiAttackComponent` | `attack_damage` | 50 | 遇到植物时每次啃食的伤害。 |
