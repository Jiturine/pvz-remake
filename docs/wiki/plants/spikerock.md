# 钢地刺

钢地刺由地刺升级而来，铺在地面上攻击经过的敌人。`SpikerockAttackComponent` 负责区域检测和伤害，`SpikerockHealthComponent` 负责生命值及受损外观，`Spikerock` 本体播放攻击动画。

## 地面攻击与车辆

敌人进入地刺范围后开始攻击循环；动画中的两次触发分别结算伤害。带有车辆弱点标记的目标会受到更高伤害，同时钢地刺自身承受一次车辆接触伤害。普通目标不会因此扣除钢地刺生命值。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SpikerockAttackComponent` | `ATTACK_CYCLE_TIME` | 1 秒 | 一轮攻击的周期。 |
| `SpikerockAttackComponent` | `attack_damage` | 20 | 每次动画触发对普通目标造成的伤害。 |
| `SpikerockAttackComponent` | `VEHICLE_DAMAGE` | 1800 | 每次动画触发对车辆弱点目标造成的伤害。 |
| `SpikerockAttackComponent` | `attack_box` | 中心 `(-5/80, 0, 0.15)`；半边长 `(15/80, 0.15, 0.2)` | 通过 `BoxRange3D` 定义贴地攻击范围。 |
| `SpikerockHealthComponent` | `max_health` | 450 | 钢地刺最大生命值。 |
| `SpikerockHealthComponent` | 车辆接触伤害 | 50 | 命中车辆弱点目标时自身承受的伤害。 |
