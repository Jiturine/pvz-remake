# 胆小菇

胆小菇平时向前方发射孢子，附近有敌人时会缩起来停止攻击。`ScaredyShroomAttackComponent` 管射击，`ScaredyShroomComponent` 管近身检测和畏缩状态，本体 `ScaredyShroom` 管动画状态。

## 畏缩与恢复

空闲时，畏缩组件检测近身敌人；若有敌人且当前没有正在完成的射击，就切换到畏缩动画。畏缩期间持续重置攻击冷却。附近敌人离开后，胆小菇播放恢复动画，回到空闲状态后才能继续正常射击。睡眠时不执行近身检测，也不会进行正常射击。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ScaredyShroomComponent` | `fear_radius` | `120/80` 场地单位 | 以植物上方为中心的近身畏缩检测半径。 |
| `ScaredyShroomAttackComponent` | `attack_damage` | 20 | 每颗孢子弹的基础伤害。 |
| `ScaredyShroomAttackComponent` | `query_box` | x: 0～100、y: −0.4～0.4、z: 0.25～0.75 | 相对植物的三维索敌范围，由 `BoxRange3D` 转到世界坐标。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
