# 雪橇僵尸

雪橇僵尸以小队形式乘雪橇沿冰道前进。雪橇实体上的 `BobsledTeamComponent` 管四名队员的位置同步、冰道外损耗和解散；`BobsledZombieMovementComponent` 管队员脱离雪橇后的步行。每名队员各有自己的生命与啃食组件。

## 雪橇与步行

队伍初次入场时创建雪橇并组成四人小队，队员随雪橇一起移动。离开冰道后雪橇持续损耗，雪橇失效时队伍解散，存活队员改为步行并可各自啃食植物。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `BobsledTeamComponent` | `speed` | 0.75 格/秒 | 乘雪橇时的速度。 |
| `BobsledZombieMovementComponent` | `speed_range` | 0.135125～0.217375 格/秒 | 脱离雪橇后的步行速度。 |
| `BobsledHealthComponent` | `max_health` | 300 | 雪橇自身耐久。 |
| `BobsledZombieHealthComponent` | `max_health` | 270 | 每名雪橇僵尸的本体最大生命值。 |
