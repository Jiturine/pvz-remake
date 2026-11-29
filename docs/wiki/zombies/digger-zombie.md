# 矿工僵尸

矿工僵尸在地下穿过防线，到达左侧后出土并向右返回。`DiggerZombieMovementComponent` 管潜行、出土和地面行动，`DiggerPickaxeMagnetizableComponent` 处理镐被磁力菇吸走，`DiggerHelmetArmorComponent` 管头盔。

## 潜行与返程

地下阶段使用贴近地面的碰撞区域，并带有 `underground` 与 `untargetable` 标签，不按地面僵尸方式啃食，也不会被普通低空子弹命中。到达出口或失去镐后开始出土；完成出土动作后恢复正常碰撞区域，在地面上寻找植物。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `DiggerZombieMovementComponent` | `tunnel_speed` | 0.825～0.85 格/秒 | 每只矿工随机选取的地下潜行速度。 |
| `DiggerZombieMovementComponent` | `TUNNEL_EXIT_X` | 0.375 场地单位 | 正常地下潜行时触发出土的横坐标；出土高度随动画进度推进。 |
| `DiggerZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
