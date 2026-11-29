# 寒冰射手

寒冰射手周期性地向前方发射寒冰豌豆。`SnowPea` 本体管射击动画和枪口位置，`SnowPeaAttackComponent` 管计时、索敌和发射，`HealthComponent` 管生命值。

## 射击过程

计时结束后，攻击组件查询前方是否有可攻击的目标；有目标才请求射击动画。动画到达出膛时点后，组件生成寒冰豌豆，并在枪口生成冰雾效果。寒冰效果由投射物命中后的逻辑处理，不是索敌组件直接施加。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SnowPea` 本体 | `projectile_marker` | 场景中的枪口标记节点 | 决定寒冰豌豆和枪口效果的位置。 |
| `SnowPeaAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击检测的随机间隔；首次等待从 0～1.5 秒随机选取。 |
| `SnowPeaAttackComponent` | `shoot_direction` | `(1, 0, 0)` | 三维发射方向，发射时按植物朝向变换。 |
| `SnowPeaAttackComponent` | `pea_speed` | 4.1625 格/秒 | 寒冰豌豆的飞行速度。 |
| `SnowPeaAttackComponent` | `query_box` | x: 0～100、y: −0.4～0.4、z: 0.25～0.75 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `SnowPeaAttackComponent` | `attack_damage` | 20 | 每颗寒冰豌豆的基础伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
