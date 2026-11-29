# 小喷菇

小喷菇向前方短距离发射孢子。`PuffShroom` 本体管射击动画和枪口位置，`PuffShroomAttackComponent` 管短程索敌、发射与枪口效果。

## 射击过程

攻击计时结束时，组件在短程盒体内寻找可攻击目标；有目标才启动射击动画。动画到达出膛时点后生成孢子弹，并在枪口生成喷射效果。植物处于睡眠状态时，攻击组件会被阻断，不再发射。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `PuffShroom` 本体 | `projectile_marker` | 场景中的枪口标记节点 | 决定孢子弹和枪口效果的位置。 |
| `PuffShroomAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击检测的随机间隔。 |
| `PuffShroomAttackComponent` | `query_box` | x: 20/80～250/80、y: −0.4～0.4、z: 0～0.7 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `PuffShroomAttackComponent` | `projectile_speed` | `333/80` 格/秒 | 孢子弹的飞行速度。 |
| `PuffShroomAttackComponent` | `attack_damage` | 20 | 每颗孢子弹的基础伤害。 |
