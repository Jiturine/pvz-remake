# 向日葵

向日葵周期性生产阳光。`Sunflower` 本体提供阳光生成位置和生产动画，`SunflowerSunProduceComponent` 管计时与生成阳光，`HealthComponent` 管生命值。

## 生产过程

种下后，生产组件启动首次计时。计时结束时，它请求播放生产动画；动画播放到产光时点后，向日葵发出信号，生产组件在标记点生成阳光。之后按另一个时间范围循环计时。生产动画与阳光出现因此不是同一时刻。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `Sunflower` 本体 | `sun_produce_marker` | 场景中的产光标记节点 | 决定阳光生成的位置。 |
| `SunflowerSunProduceComponent` | `create_time_range_first` | 3～12.5 秒 | 种下后首次生产的均匀随机等待时间。 |
| `SunflowerSunProduceComponent` | `create_time_range_other` | 23.5～25 秒 | 后续每次生产的均匀随机间隔。 |
| `SunflowerSunProduceComponent` | `sun_value` | 25 | 每次生成的阳光价值。 |
| `SunflowerSunProduceComponent` | `produce_speed` | 1 | 生产速度倍率；计时间隔除以该值。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
