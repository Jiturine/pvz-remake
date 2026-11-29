# 旗帜僵尸

旗帜僵尸使用普通僵尸的移动与啃食组件，`FlagZombieHealthComponent` 管生命阶段，`FlagZombieDropComponent` 管手臂、头部及旗帜掉落。旗帜本体不提供独立护甲，主要区别是固定的前进速度。

## 行动流程

旗帜僵尸沿所在行前进，遇到植物后由 `NormalZombieAttackComponent` 停步并在啃食动画时结算伤害。进入泳池时沿用普通僵尸的水面处理。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `NormalZombieMovementComponent` | `speed_range` | 固定为 0.264375 格/秒 | 旗帜僵尸注册时覆盖普通僵尸的速度范围。 |
| `NormalZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
| `FlagZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
