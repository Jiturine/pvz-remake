# 小鬼僵尸

小鬼僵尸可以由巨人投进防线，也可以作为独立实体出现。`ImpMovementComponent` 负责空中抛射、落地后行走及水面处理，`ImpHealthComponent` 管生命，`ImpAttackComponent` 管啃食。

## 抛射与落地

巨人创建小鬼后把目标横坐标交给移动组件。小鬼按抛物线飞行，落地后切换为行走状态，遇到植物时按普通啃食流程攻击。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ImpMovementComponent` | `throw_speed` | 3.75 格/秒 | 投掷阶段的水平速度。 |
| `ImpMovementComponent` | `throw_gravity` | 6.25 格/秒² | 投掷阶段的重力加速度。 |
| `ImpHealthComponent` | `max_health` | 270 | 小鬼最大生命值。 |
| `ImpAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
