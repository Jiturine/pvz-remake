# 大喷菇

大喷菇在前方范围内喷出穿透性烟雾。`FumeShroom` 本体管射击动画和烟雾位置，`FumeShroomAttackComponent` 管计时、索敌、范围伤害与烟雾效果。

## 喷射过程

计时结束时，组件先检查前方攻击区域是否有目标；有目标才请求射击动画。动画到达伤害时点后，组件再次查询该区域，对其中每个可攻击目标结算一次伤害，并使用绕过前置盾牌的伤害模式。烟雾云是视觉效果，伤害由攻击组件直接结算。睡眠时攻击组件被阻断。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `FumeShroomAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击检测的随机间隔。 |
| `FumeShroomAttackComponent` | `attack_width` | `340/80` 场地单位 | 攻击区域的横向长度。 |
| `FumeShroomAttackComponent` | `query_box` | x: 20/80～360/80、y: −0.4～0.4、z: 0～0.7 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `FumeShroomAttackComponent` | `attack_damage` | 20 | 区域内每个目标受到的伤害。 |
