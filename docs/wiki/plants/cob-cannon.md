# 玉米加农炮

玉米加农炮占用相邻两格，由玉米投手升级而来。`CobCannon` 本体管理装填、瞄准与发射动画，`CobCannonComponent` 处理鼠标选点、炮弹飞行和爆炸结算。

## 手动瞄准

装填完成后点击炮身进入选点，再点击场地内的位置发射；右键可取消选点。炮弹在动画发射时离开炮身，飞至指定位置后对爆炸范围内的敌人造成伤害。发射后开始下一轮装填。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `CobCannonComponent` | `initial_arm_time` | 5 秒 | 放置后首次进入可发射状态前的等待时间。 |
| `CobCannonComponent` | `reload_arm_time` | 30 秒 | 每次发射后的装填时间。 |
| `CornCobMovementComponent` | `ascent_time`、`descent_time` | 0.88 秒、0.825 秒 | 炮弹上升与下降阶段的时长，合计 1.705 秒。 |
| `CobCannonComponent` | `blast_damage` | 1800 | 爆炸伤害。 |
| `CobCannonComponent` | `blast_radius` | 1.4375 格 | 爆炸范围半径。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
