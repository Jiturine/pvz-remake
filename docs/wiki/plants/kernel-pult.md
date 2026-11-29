# 玉米投手

玉米投手向同排前方目标投掷玉米粒或黄油。`KernelPultAttackComponent` 复用投手通用索敌与弹道，并在每次攻击前选择弹种；本体 `KernelPult` 显示当前装载的弹丸。

## 弹种选择

每次准备投掷时，组件独立随机选择弹种：25% 的概率投黄油，其余投玉米粒。动画真正抛出时重新寻找有效目标并计算抛物线落点。黄油与玉米粒有不同的伤害和命中效果。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `LobbedPlantAttackComponent` | `attack_cd_range` | 2.86～3 秒 | 投手通用的后续攻击周期。 |
| `KernelPultAttackComponent` | 黄油概率 | 25% | 每次攻击独立随机选择黄油的概率。 |
| `KernelPultAttackComponent` | 黄油伤害 | 40 | 投出黄油时的直接伤害。 |
| `KernelPultAttackComponent` | 玉米粒伤害 | 20 | 投出玉米粒时的直接伤害。 |
