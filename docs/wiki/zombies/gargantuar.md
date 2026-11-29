# 巨人僵尸

巨人僵尸接近植物后砸击，并在生命降到一半以下时投出一只小鬼。`GargantuarAttackComponent` 负责检测砸击目标和结算重击，`GargantuarComponent` 负责一次性投掷，`GargantuarMovementComponent` 管移动，`GargantuarHealthComponent` 管生命阶段。

## 砸击与投掷

巨人发现近处目标后播放砸击动画，在命中时点压扁植物；钢地刺走专门的接触伤害流程。生命降到一半以下且距离满足条件时，巨人优先投出背上的小鬼，此后不再重复投掷。默认投掷参考横坐标为 `(360 + 65.802643 - 40) / 80`，巨人过于靠左时不再投掷；落点还会按距离随机回收，屋顶另作水平距离修正。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `GargantuarComponent` | 投掷阈值 | 当前生命低于 1500 | 决定何时可以投出小鬼。 |
| `GargantuarComponent` | `min_throw_distance` | 0.5 格 | 自身横坐标减去 `throw_reference_x` 必须大于此值，才允许投掷。 |
| `GargantuarAttackComponent` | `query_box` | 中心 `(-14.5/80, 0, 39/40)`；半边长 `(89/160, 0.15, 154/160)` | 随巨人朝向转换的砸击索敌范围。 |
| `GargantuarHealthComponent` | `max_health` | 3000 | 巨人最大生命值。 |
