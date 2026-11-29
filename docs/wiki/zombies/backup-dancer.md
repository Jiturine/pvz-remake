# 伴舞僵尸

伴舞僵尸通常由舞王召唤，与舞王共享编队节奏。`BackupDancerFormationComponent` 记录所属队伍，`DancerMovementComponent` 控制舞步与移动，`GraveRisingComponent` 负责召唤时的出土过程。

## 出场与行动

伴舞从指定槽位出土，完成出场动作后随队伍前进。离开编队或失去舞王时，行动由自身组件继续处理；遇到植物仍使用通用啃食组件。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `GraveRisingComponent` | `duration` | 1.5 秒 | 伴舞出土动作的时长。 |
| `GraveRisingComponent` | `depth` | 2.5 格 | 出土前的下沉深度。 |
| `DancerHealthComponent` | `max_health` | 270 | 伴舞最大生命值。 |
| `DancerAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
