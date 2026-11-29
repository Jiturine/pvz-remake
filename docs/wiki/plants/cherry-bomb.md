# 樱桃炸弹

樱桃炸弹在种下后短暂引爆。`CherryBombComponent` 管引信、范围伤害和爆炸效果；`CherryBombHealthComponent` 管它在引信期间的特殊受伤规则。

## 爆炸过程

种下后，引信开始倒计时并播放引爆动画。引信结束时，爆炸组件以植物位置为中心查询范围内的敌方角色，对每个目标结算一次灰烬伤害，生成爆炸效果，然后移除樱桃炸弹。被碾压时会立即引爆。

引信期间，`CherryBombHealthComponent` 会忽略僵尸啃食伤害；这条规则属于樱桃炸弹自身，并非所有爆炸植物的共同规则。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `CherryBombComponent` | `fuse_duration` | 1 秒 | 种下后到结算爆炸的时间。 |
| `CherryBombComponent` | `blast_radius` | 115/80 场地单位 | 三维球形爆炸查询的半径。 |
| `CherryBombComponent` | `damage` | 1800 | 对范围内目标造成的灰烬伤害。 |
| `CherryBombHealthComponent` | `max_health` | 300 | 植物最大生命值；啃食伤害仍由该组件拦截。 |
