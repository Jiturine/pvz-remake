# 魅惑菇

魅惑菇在清醒状态下被僵尸啃食时，会让攻击它的僵尸转向己方，并消耗自身。这个反制行为由 `HypnoShroomHealthComponent` 处理；本体 `HypnoShroom` 提供睡眠状态。

## 受击反制

生命组件收到啃食伤害时，先检查伤害来源是否为僵尸以及魅惑菇是否清醒。条件满足时，它给该僵尸施加魅惑状态，生成效果，再以自身当前生命值结算伤害并移除魅惑菇。本次啃食不会按普通固定伤害继续结算。睡眠时则退回普通生命组件的受伤流程。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `HypnoShroomHealthComponent` | `max_health` | 300 | 植物最大生命值。 |
| `HypnoShroomHealthComponent` | 魅惑状态 ID | `vanilla:mind_controlled` | 施加给啃食者的状态。 |
| `HypnoShroomHealthComponent` | `PARTICLE_OFFSET` | `(0, -50)` 像素 | 魅惑效果相对僵尸的位置。 |
