# 路灯花

路灯花提供持续的照明效果。它没有单独的攻击组件；`PlanternComponent` 在种下时于本体的 `shine_marker` 位置创建光晕，`FogLightComponent` 提供驱雾范围，供场地迷雾规则查询。

## 照明过程

植物放置后，`PlanternComponent` 只创建一份照明效果并附在植物节点下；照明位置随植物的标记点确定。路灯花的主要作用是提供持续的可见区域，而不是周期性结算伤害。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `Plantern` 本体 | `shine_marker` | 场景中的照明标记节点 | 决定照明效果生成的位置。 |
| `Plantern` 本体 | `idle_time_scale` | 实例创建时随机生成 | 控制闲置动画播放速度。 |
| `FogLightComponent` | `grid_half_extents`、`max_grid_distance` | `(3, 2)`、4 | 注册时设置的驱雾矩形半范围和最大网格距离。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
