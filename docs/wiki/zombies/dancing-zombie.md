# 舞王僵尸

舞王僵尸在行进中召唤伴舞。`DancingZombieFormationComponent` 负责编队、召唤和补位，`DancerMovementComponent` 管群体舞步与移动；啃食及本体生命仍由通用组件处理。

## 伴舞编队

舞王进入场地后先完成入场阶段，再在四个预定位置召唤伴舞。伴舞阵亡后，编队组件可在后续周期补充；舞王与伴舞的移动和冰缓状态会按编队逻辑协调。召唤会跳过无效位置和水路；舞王死亡后，伴舞脱离编队并继续独立行动。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `DancingZombieFormationComponent` | `intro_time_range` | 3～3.11 秒 | 入场阶段的随机时长。 |
| `DancingZombieFormationComponent` | `resummon_delay` | 1 秒 | 补充伴舞前的等待时间。 |
| `DancingZombieFormationComponent` | `SLOT_OFFSETS` | 上、下、左、右四个位置 | 伴舞相对舞王的编队槽位。 |
| `DancerHealthComponent` | `max_health` | 500 | 舞王本体最大生命值。 |
