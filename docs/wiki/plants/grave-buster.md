# 墓碑吞噬者

墓碑吞噬者种在墓碑上，完成吞噬后移除墓碑和自身。`GraveBuster` 本体管落地动画，`GraveBusterComponent` 管吞噬计时、下沉表现与墓碑移除。

## 吞噬过程

落地动画结束后，组件开始吞噬计时并生成碎屑效果。吞噬期间，植物的位置逐步下沉；计时完成时，组件查找所在格的墓碑，移除墓碑，播放结束效果并移除自身。吞噬期间仍有生命组件和几何体，因此可以受到攻击。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `GraveBusterComponent` | `eating_duration` | 4 秒 | 落地后吞噬墓碑的时长。 |
| `GraveBusterComponent` | `START_HEIGHT_PIXELS` | 40 像素 | 吞噬开始时相对地面的高度。 |
| `GraveBusterComponent` | `SINK_DISTANCE_PIXELS` | 30 像素 | 吞噬期间累计下沉的距离。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
