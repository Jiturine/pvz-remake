# 裂荚射手

裂荚射手可向前、向后分别攻击。`SplitPeaAttackComponent` 管两侧索敌、计时和豌豆生成，本体 `SplitPea` 为两张嘴提供各自的动画和发射标记。

## 双向射击

主计时器结束前 0.25 秒，若后方有目标就先请求后向第一发；到期时尝试前向一发，并在本轮已请求后向第一发的情况下请求后向第二发。每个方向只在对应一侧有可攻击目标时请求动画，真正的豌豆仍在动画出膛时点生成。连续的后向请求会排队，以免重启动画吞掉上一发。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SplitPea` 本体 | `front_projectile_marker`、`rear_projectile_marker` | 两侧枪口标记节点 | 分别决定前、后豌豆的生成位置。 |
| `SplitPeaAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 主攻击周期的随机间隔。 |
| `SplitPeaAttackComponent` | `REAR_SHOT_LEAD` | 0.25 秒 | 后向第一发相对主计时结束的提前量。 |

| `SplitPeaAttackComponent` | `query_box` | x: 0～10、y: −0.4～0.4、z: 0.25～0.75 | 局部索敌范围；按前后射击方向镜像到世界坐标。 |
| `SplitPeaAttackComponent` | `attack_damage` | 20 | 每颗豌豆的基础伤害。 |
