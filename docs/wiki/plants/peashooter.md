# 豌豆射手

豌豆射手是向前方发射豌豆的植物。`PeaShooter` 本体负责射击动画和发射位置，`PeaShooterAttackComponent` 负责攻击计时、索敌和生成豌豆，`HealthComponent` 负责生命值。

## 射击过程

种下后，攻击组件启动计时器。计时结束时，它查询植物前方是否有可以攻击的目标；有目标才请求播放 `Shooting` 动画。动画播放到出膛位置时，通过方法轨道触发 `PeaShooter.animation_shoot` 信号，攻击组件收到信号后生成豌豆。因此，**计时结束不等于子弹立即出现**。

子弹的起点由 `PeaShooter.projectile_marker` 指定。生成时，攻击组件把攻击伤害、植物阵营、发射方向和速度交给豌豆及其移动组件。豌豆之后独立飞行、检测碰撞并造成伤害。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `PeaShooter` 本体 | `projectile_marker` | 场景中的枪口标记节点 | 决定豌豆生成的位置。 |
| `PeaShooterAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击检测的均匀随机间隔；首次种下时的等待时间从 0～1.5 秒均匀随机选取。 |
| `PeaShooterAttackComponent` | `shoot_direction` | `(1, 0, 0)` | 三维发射方向，默认朝战场右侧；发射时会按植物朝向变换。 |
| `PeaShooterAttackComponent` | `pea_speed` | 4.1625 格/秒 | 生成豌豆时赋给 `FlyMovementComponent` 的飞行速度。 |
| `PeaShooterAttackComponent` | `query_box` | x: 0～100、y: −0.4～0.4、z: 0.25～0.75 | 通过 `BoxRange3D.from_axis_ranges()` 定义相对植物的索敌盒体；查询时用 `to_world()` 叠加植物的三维位置并处理朝向。 |
| `PeaShooterAttackComponent` | `attack_damage` | 20 | 每颗豌豆的基础伤害，由豌豆射手的注册配置初始化。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值，由豌豆射手的注册配置初始化。 |

索敌范围只决定**何时开始射击**，并不保证发出的豌豆一定命中；实际命中由投射物的碰撞检测决定。

