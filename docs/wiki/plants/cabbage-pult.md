# 卷心菜投手

卷心菜投手向同排前方目标投掷抛物线卷心菜。`CabbagePultAttackComponent` 复用投手通用攻击调度，本体 `CabbagePult` 管投掷动画与弹丸标记。

## 投掷过程

计时结束时，攻击组件寻找同排前方最近的可攻击目标，并请求投掷动画。动画到达抛出时点后，它会再次寻找目标；若原目标已经消失，可以改投当前有效目标。弹丸按目标位置和移动预判计算落点，再由抛物线移动组件飞向该处。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `LobbedPlantAttackComponent` | `attack_cd_range` | 2.86～3 秒 | 投手通用的后续攻击周期。 |
| `LobbedMovementComponent` | `FLIGHT_TIME` | 1.2 秒 | 弹丸飞行时间；对启用地面移动的目标，以此时间和当前有效速度预判横向落点。 |
| `CabbagePultAttackComponent` | 单发伤害 | 40 | 卷心菜的伤害，由投手攻击逻辑提供。 |
