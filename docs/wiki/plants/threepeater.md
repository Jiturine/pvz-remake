# 三线射手

三线射手可向所在行及相邻两行发射豌豆。`ThreepeaterAttackComponent` 管跨行索敌、可发射行和生成豌豆，本体 `Threepeater` 管三颗头的射击动画。

## 跨行射击

攻击组件分别检查上、中、下三行的前方目标；只要其中一行有可攻击目标，就请求射击动画。出膛时总共生成三颗豌豆，分别射向这三行；位于最上或最下边界时，越界的那一发会补到自身行。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ThreepeaterAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击周期的随机间隔。 |
| `ThreepeaterAttackComponent` | `query_box` | x: 0～100、y: −0.4～0.4、z: 0～1 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `ThreepeaterAttackComponent` | `pea_speed` | `3.33 × 100/80` 格/秒 | 豌豆飞行速度。 |
| `ThreepeaterAttackComponent` | `attack_damage` | 20 | 每颗豌豆的基础伤害。 |
