# 香蒲

香蒲在水中的睡莲上升级种植，向场上的敌人发射追踪尖刺。`Cattail` 本体负责发射动画和出手位置，`CattailAttackComponent` 负责选目标、双发节奏与生成尖刺，尖刺自身负责追踪飞行。

## 索敌与双发

组件优先选择飞行目标，其次选择距离较近的可攻击目标。每轮请求两次发射，尖刺在动画出膛时生成，并在飞行中追踪选中的敌人。

`CattailSupportComponent` 允许外壳层植物叠放在香蒲上。香蒲被铲除、偷走等原因移走时，若外壳仍存在且缺少其他底座，会留下睡莲支撑外壳。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `Cattail` 本体 | `projectile_marker` | 场景中的发射标记节点 | 决定尖刺生成位置。 |
| `CattailAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 每轮攻击的随机间隔。 |
| `CattailAttackComponent` | `attack_damage` | 20 | 每根尖刺的基础伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
