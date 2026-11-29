# 跳跳僵尸

跳跳僵尸凭借弹跳杆越过植物。`PogoZombieMovementComponent` 管周期弹跳、跨越目标和失去弹跳杆后的地面行动，`PogoZombieAttackComponent` 管普通啃食。

## 弹跳与阻挡

持杆时按弹跳动画进度更新高度、检测前方植物，并尝试在空中越过；高坚果会阻挡这次跨越。弹跳杆被移除后，僵尸切换为地面行走，遇到植物后啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |

| `PogoZombieMovementComponent` | `bounce_altitude` | 0.5 格 | 弹跳高度。 |
| `PogoZombieMovementComponent` | `bounce_speed` | 0.5625 格/秒 | 持杆移动速度。 |
| `PogoZombieHealthComponent` | `max_health` | 500 | 本体最大生命值。 |
