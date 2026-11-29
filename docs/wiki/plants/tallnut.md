# 高坚果

高坚果以更高的生命值阻挡僵尸，并带有阻止翻越的标记。`TallnutHealthComponent` 管破损阶段及被啃食后的动画停顿，本体 `Tallnut` 管破损外观。

## 受伤表现

生命值低于两个阈值时，生命组件依次切换破损外观并生成碎屑。进入严重破损阶段后还会停用眨眼。被僵尸伤害后，闲置动画暂停 1 秒，再恢复播放。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `TallnutHealthComponent` | `max_health` | 8000 | 植物最大生命值。 |
| `TallnutHealthComponent` | `crack_ratio_1` | 2/3 | 生命值低于这一比例时进入首次破损阶段。 |
| `TallnutHealthComponent` | `crack_ratio_2` | 1/3 | 生命值低于这一比例时进入严重破损阶段。 |
