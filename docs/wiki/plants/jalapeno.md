# 火爆辣椒

火爆辣椒引爆后沿整行燃烧。`JalapenoComponent` 管引信、整行伤害和火焰效果；本体 `Jalapeno` 管爆炸动画。

## 整行燃烧

种下后组件启动引信，结束时查询同一行的敌方角色，移除目标已有的冰冻与减速状态，再结算灰烬伤害。同一行的僵王冰球也会被销毁。爆炸还会生成沿行铺开的火焰，并使该行冰道进入融化过程，最后移除辣椒。被碾压时可以立即引爆。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `JalapenoComponent` | `fuse_duration` | 1 秒 | 种下后到引爆的时间。 |
| `JalapenoComponent` | `damage` | 1800 | 同行目标受到的灰烬伤害。 |
| `JalapenoComponent` | `ROW_FLAME_COUNT` | 12 | 沿行生成的火焰段数。 |
| `JalapenoComponent` | `_row_box()` | x: −1～棋盘右边界+1；y: 本行中心±0.4；z: −1～3 | 根据当前棋盘生成整行 `BoxRange3D`，供伤害查询和线框共用。 |
| `JalapenoHealthComponent` | `max_health` | 300 | 植物最大生命值。 |
