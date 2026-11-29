# 睡莲

睡莲占据水面格子的底部位置，为同格植物提供种植底座。`LilyPadComponent` 管随水面起伏的位置同步；本体 `LilyPad` 管外观，`LilyPadHealthComponent` 管受伤规则。

## 水面浮动

组件按自身计时计算正弦浮动高度，更新睡莲的三维高度，再同步同格其他植物的高度和阴影表面位置。因此放在睡莲上的植物会跟着水面上下浮动。睡莲只允许种在水路，底部格位由关卡种植规则管理。`LilyPadHealthComponent` 还会在种下后的 1 秒内忽略伤害。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `LilyPadComponent` | `FLOAT_AMPLITUDE`、`float_period` | 2/80 场地单位、1.9～2.1 秒 | 正弦浮动的振幅与每株随机选取的周期。 |
| `LilyPadHealthComponent` | `max_health` | 300 | 睡莲最大生命值。 |
| `LilyPadHealthComponent` | `invulnerable_time_left` | 1 秒 | 种下后忽略伤害的剩余时间。 |
