# 地刺

地刺贴地攻击经过的僵尸，并能重创特定车辆。`SpikeweedAttackComponent` 管附近目标检测、攻击动画和伤害结算。地刺带有不可作为普通攻击目标及尖刺标签，只能种在有坚实地面的陆地格。

## 接触攻击

组件发现攻击框内有可攻击目标后启动攻击动画，动画到达伤害时点再查询一次并结算伤害。普通目标受尖刺伤害，带有车辆易受尖刺伤害标签的目标受到更高伤害；命中这种车辆后地刺会被移除。地下目标和已被缠绕水草锁定的目标不会进入这次攻击列表。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SpikeweedAttackComponent` | `ATTACK_CYCLE_TIME` | 1 秒 | 一轮攻击状态的时长。 |
| `SpikeweedAttackComponent` | `attack_damage` | 20 | 对普通目标的单次伤害。 |
| `SpikeweedAttackComponent` | `VEHICLE_DAMAGE` | 1800 | 对易受尖刺伤害车辆的单次伤害。 |
| `SpikeweedAttackComponent` | `attack_box` | 中心 `(-5/80, 0, 0.15)`；半边长 `(15/80, 0.15, 0.2)` | 通过 `BoxRange3D` 定义贴地攻击框。 |
