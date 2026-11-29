# 阳光菇

阳光菇先以小形态生产小阳光，成长后生产普通阳光。`SunShroomComponent` 管成长计时，本体 `SunShroom` 管形态与动画，`SunShroomSunProduceComponent` 管产光周期和阳光价值。

## 成长与生产

小形态保持 120 秒后开始成长动画，动画完成才进入大形态。产光计时结束时，生产组件根据当前形态选择阳光价值并请求发光动画；动画到达产光时点后生成阳光。成长动画和睡眠期间，生产计时暂停。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SunShroomComponent` | `growth_time` | 120 秒 | 小形态到成长动画开始的时间。 |
| `SunShroomSunProduceComponent` | `first_interval` | 3～12.5 秒 | 首次产光的随机间隔。 |
| `SunShroomSunProduceComponent` | `regular_interval` | 23.5～25 秒 | 后续产光的随机间隔。 |
| `SunShroomSunProduceComponent` | `sun_value` | 小形态 15；大形态 25 | 每次生成的阳光价值，由当前形态决定。 |
