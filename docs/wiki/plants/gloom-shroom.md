# 忧郁菇

忧郁菇由大喷菇升级而来，向四周喷射烟雾。`GloomShroom` 本体管理睡眠与喷射动画，`GloomShroomAttackComponent` 负责周围索敌、烟雾效果和范围伤害。

## 环绕攻击

清醒且周围存在目标时，组件按攻击间隔启动动画。动画中的伤害时点重复检测周围敌人并结算伤害，烟雾效果与实际命中分别处理。白天睡眠会阻止攻击。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `GloomShroomAttackComponent` | `attack_cd_range` | 1.86～2 秒 | 两轮喷射之间的随机间隔。 |
| `GloomShroomAttackComponent` | `query_box` | x、y: −1.5～1.5；z: 0～0.75 | 通过 `BoxRange3D` 定义周围索敌范围。 |
| `GloomShroomAttackComponent` | `attack_damage` | 20 | 每次伤害时点对目标造成的基础伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
