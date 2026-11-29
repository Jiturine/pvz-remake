# 火炬树桩

火炬树桩改变穿过火焰的豌豆类型。`TorchwoodComponent` 管火焰区域检测和投射物替换，本体 `Torchwood` 管外观。它还通过 `FogLightComponent` 提供小范围驱雾。

## 豌豆转换

组件记录进入火焰区域的豌豆，等豌豆完整离开该区域才完成转换。普通豌豆变为火焰豌豆，寒冰豌豆变为普通豌豆。替换时保留原投射物的运动组件和进行中的轨迹；若豌豆在区域内先命中目标，则不再转换。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `TorchwoodComponent` | `ignition_box` | 中心 `(0, 0, 49/80)`；半边长 `(12/80, 0.4, 20/80)` | 通过 `BoxRange3D` 定义火焰检测范围。 |
| `TorchwoodComponent` | `fire_pea_damage` | 40 | 转换后的火焰豌豆伤害。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
