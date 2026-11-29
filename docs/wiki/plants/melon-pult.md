# 西瓜投手

西瓜投手向前方投掷西瓜。`MelonPult` 本体提供投掷动画和出手位置，`MelonPultAttackComponent` 负责索敌与投射物生成；西瓜落地后由投射物自身结算伤害。

## 投掷流程

组件发现前方目标后启动投掷动画；动画到达出手时点才生成西瓜。西瓜按抛物线飞向目标，命中时对目标和周围敌人造成伤害。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `LobbedPlantAttackComponent` | `attack_cd_range` | 2.86～3 秒 | 两轮投掷之间的随机间隔。 |
| `MelonPultAttackComponent` | `attack_damage` | 80 | 生成西瓜时赋给投射物的直击伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
