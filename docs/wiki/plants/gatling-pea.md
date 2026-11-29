# 机枪射手

机枪射手由双发射手升级而来，每轮向前方发射四颗豌豆。`GatlingPea` 本体负责动画与枪口位置，`GatlingPeaAttackComponent` 负责索敌、攻击计时和发射。

## 四连发

前方有可攻击目标时，组件请求一轮射击；四颗豌豆分别在射击动画的出膛时点生成。每颗豌豆独立飞行并造成伤害。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `GatlingPea` 本体 | `projectile_marker` | 场景中的枪口标记节点 | 决定豌豆生成位置。 |
| `GatlingPeaAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 每轮攻击的随机间隔。 |
| `GatlingPeaAttackComponent` | `query_box` | x: 0～100、y: −0.4～0.4、z: 0.25～0.75 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `GatlingPeaAttackComponent` | `pea_speed` | 4.1625 格/秒 | 豌豆飞行速度。 |
| `GatlingPeaAttackComponent` | `attack_damage` | 20 | 每颗豌豆的基础伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
