# 冰车僵尸

冰车僵尸沿所在行驶入，碾压植物并在身后形成冰道。`ZomboniMovementComponent` 管移动、碾压与铺冰，`ZomboniHealthComponent` 管车体生命及损坏状态。

## 行驶与碾压

车辆每次移动时检测前方植物，接触的植物受到碾压；冰道按车身后方的位置更新。钢地刺可利用车辆弱点造成高额伤害并触发轮胎损坏后的死亡过程。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ZomboniMovementComponent` | `speed` | 0.3125 格/秒 | 冰车的基础行驶速度。 |
| `ZomboniHealthComponent` | `flat_tire_death_time` | 2.8 秒 | 轮胎损坏后的死亡过程时长。 |
| `ZomboniMovementComponent` | `_crush_box()` | 半边长 `(133/160, 0.3, 140/160)`；中心取车身原版偏移 | 构造 `BoxRange3D` 供碾压查询与调试线框共用。 |
| `ZomboniHealthComponent` | `max_health` | 1350 | 车体最大生命值。 |
