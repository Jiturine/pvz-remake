# 双子向日葵

双子向日葵由向日葵升级而来，每次生产两份阳光。`TwinSunflower` 本体提供两个阳光生成位置和生产动画，`TwinSunflowerSunProduceComponent` 负责计时与生成阳光。

## 生产流程

首次计时结束后播放生产动画；动画到达产出时点，分别在两个标记位置生成阳光。之后按重复间隔继续生产。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `TwinSunflower` 本体 | `sun_produce_marker_1`、`sun_produce_marker_2` | 场景中的两个标记节点 | 决定两份阳光的生成位置。 |
| `TwinSunflowerSunProduceComponent` | `create_time_range_first` | 3～12.5 秒 | 首次生产前的随机等待时间。 |
| `TwinSunflowerSunProduceComponent` | `create_time_range_other` | 23.5～25 秒 | 后续两次生产之间的随机间隔。 |
| `SunProduceComponent` | `sun_value` | 25 | 每份阳光的数值。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
