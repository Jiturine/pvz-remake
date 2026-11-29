# 气球僵尸

气球僵尸悬在地面上方飞行，通常越过地面植物。`BalloonZombieMovementComponent` 管飞行高度、移动和气球破裂后的落地阶段，`BalloonZombieHealthComponent` 管本体生命。

## 飞行与落地

气球仍在时，移动组件抬高实体碰撞区域，使普通地面攻击难以命中；气球被打破后播放落地过程，随后改用地面行走和啃食。吹风效果可直接将仍在飞行的气球僵尸吹离场地。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `BalloonZombieMovementComponent` | `flying_altitude` | 0.05 格（4/80） | 飞行时的附加高度。 |
| `BalloonZombieMovementComponent` | `flying_speed` | 0.2875～0.4625 格/秒 | 飞行速度。 |
| `BalloonZombieMovementComponent` | `speed_range` | 0.135125～0.217375 格/秒 | 落地后的随机目标速度。 |
| `BalloonZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
