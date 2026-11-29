# 磁力菇

磁力菇吸取附近僵尸身上的可磁化装备。`MagnetShroomComponent` 管目标选择、装备提取与充能，本体 `MagnetShroom` 管吸取动画和准备状态。

## 吸取过程

清醒且充能结束后，组件搜索附近僵尸的可磁化组件，排除离地、入水中和已失去头部的目标，并在最多相差两行的范围内选出目标。成功提取装备后，组件让装备图像向磁力菇移动，开始下一次充能。睡眠会暂停索敌和充能，但已吸出的装备图像仍保留。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `MagnetShroomComponent` | `recharge_duration` | 15 秒 | 两次吸取之间的充能时间。 |
| `MagnetShroomComponent` | `normal_radius` | 270 像素 | 普通目标的最大检测距离。 |
| `MagnetShroomComponent` | `eating_radius` | 320 像素 | 正在啃食的目标的最大检测距离。 |
| `MagnetShroomComponent` | `ARRIVAL_DISTANCE` | 0.5 像素 | 装备图像与目标标记点的屏幕距离小于此值时，直接对齐目标。 |
