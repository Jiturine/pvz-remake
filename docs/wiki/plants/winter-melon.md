# 冰瓜

冰瓜由西瓜投手升级而来，向前方投掷带减速效果的西瓜。`WinterMelon` 本体负责投掷动画，`WinterMelonAttackComponent` 负责索敌和生成投射物；投射物在命中时结算伤害及寒冷效果。

## 投掷流程

前方有目标时启动投掷动画，动画到达出手时点后生成冰瓜。冰瓜飞到目标附近造成范围伤害，并给受到影响的敌人附加寒冷效果。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `WinterMelonAttackComponent` | `attack_cd_range` | 2.86～3 秒 | 两轮投掷之间的随机间隔。 |
| `WinterMelonAttackComponent` | `attack_damage` | 80 | 冰瓜的基础伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
