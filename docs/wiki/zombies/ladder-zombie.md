# 梯子僵尸

梯子僵尸携梯快速前进，遇到坚果类或外壳层植物时架设梯子。`LadderZombieComponent` 负责检测目标和放梯，`LadderShieldComponent` 负责携带梯子的防护，`LadderZombieMovementComponent` 管移动阶段。

## 放梯

携梯时，组件优先寻找前方尚未架梯的坚果或外壳层植物。放梯动画完成后，在目标格生成可供其他僵尸攀越的梯子，并移除自身携带的梯子；失去梯子后改用普通速度行走、啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `LadderZombieMovementComponent` | `speed_range` | 0.464125～0.475875 格/秒 | 携梯时的随机地面移动速度。 |
| `LadderZombieComponent` | `normal_speed_range` | 0.135125～0.217375 格/秒 | 失去梯子后的随机地面移动速度。 |
| `LadderZombieComponent` | `query_box` | 中心 `(-0.3, 0, 0.5)`；半边长 `(0.3125, 0.15, 0.5)` | 随僵尸朝向转换的放梯索敌范围。 |
| `LadderZombieHealthComponent` | `max_health` | 500 | 本体最大生命值。 |
