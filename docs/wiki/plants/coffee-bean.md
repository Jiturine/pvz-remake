# 咖啡豆

咖啡豆叠放在同格的睡眠植物上，用于唤醒它。`CoffeeBeanComponent` 管目标查找和唤醒，本体 `CoffeeBean` 管碎裂动画。

## 唤醒过程

咖啡豆放置后等待 1 秒，再开始碎裂动画，并查找同格睡眠植物，通过 `MushroomWakeupComponent` 启动唤醒。动画结束后咖啡豆移除自身。种植规则要求格子里有可唤醒目标，咖啡豆本身占用覆盖层位置，不作为普通植物攻击目标。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `CoffeeBeanComponent` | `_activated` | `false` | 防止同一株咖啡豆重复唤醒目标。 |
| `CoffeeBeanPlantingRequirementComponent` | `evaluate()` | 要求同格存在睡眠植物 | 校验落点，将该植物设为位置目标，并取消额外底座要求。 |
