# 投篮车僵尸

投篮车僵尸在远处向植物投掷篮球，接近后继续前进并碾压植物。`CatapultZombieAttackComponent` 负责选目标与投射，`CatapultZombieMovementComponent` 负责移动和碾压，`CatapultZombieHealthComponent` 管车体生命。

## 投射与碾压

在射程内找到植物时停下投篮，发射由动画时点触发；无可投目标或弹药用尽后继续驶入。车身接触植物时执行碾压，钢地刺可针对车辆弱点造成高额伤害。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `CatapultZombieMovementComponent` | `speed` | 0.2875～0.4625 格/秒 | 实例入场时随机选取的车辆行驶速度。 |
| `CatapultZombieAttackComponent` | `shoot_max_x` | 8.125 格 | 允许开始投射的场地横向阈值。 |
| `CatapultZombieAttackComponent` | `reload_time` | 3 秒 | 两次投射之间的装填时间。 |
| `CatapultZombieAttackComponent` | `ammo` | 20 | 初始篮球数量；每次投篮动画结束扣除一枚。 |
| `CatapultZombieMovementComponent` | `crush_box` | x: (10−65.049774)/80～(143−65.049774)/80；y: −0.3～0.3；z: 0～1.75 | 相对车体根节点的碾压盒体。 |
| `CatapultZombieHealthComponent` | `max_health` | 850 | 车体最大生命值。 |
