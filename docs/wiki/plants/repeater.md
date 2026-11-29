# 双发射手

双发射手每轮向前方发射两颗豌豆。`Repeater` 本体管射击动画和枪口位置，`RepeaterAttackComponent` 管计时、索敌和两次发射请求，`HealthComponent` 管生命值。

## 连续射击

攻击计时接近结束时，若前方有目标，组件先请求第一发；到计时结束时再请求第二发。两次请求相隔 0.25 秒。每颗豌豆仍由射击动画到达出膛时点后生成；若前一次动画尚未出膛，后一次请求会排队，避免重启动画吞掉第一发。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `Repeater` 本体 | `projectile_marker` | 场景中的枪口标记节点 | 决定两颗豌豆的生成位置。 |
| `RepeaterAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 每轮攻击的随机计时间隔。 |
| `RepeaterAttackComponent` | `FIRST_SHOT_REMAINING_TIME` | 0.25 秒 | 第一发相对第二发的提前时间。 |
| `RepeaterAttackComponent` | `pea_speed` | 4.1625 格/秒 | 豌豆飞行速度。 |
| `RepeaterAttackComponent` | `query_box` | x: 0～100、y: −0.4～0.4、z: 0～1 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `RepeaterAttackComponent` | `attack_damage` | 20 | 每颗豌豆的基础伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
