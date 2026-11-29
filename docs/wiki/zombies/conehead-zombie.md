# 路障僵尸

路障僵尸在普通僵尸基础上增加头部路障。`ConeArmorComponent` 单独保存路障耐久并切换破损外观；`NormalZombieHealthComponent` 保存本体生命，移动与啃食仍由普通僵尸组件处理。

## 防具与本体

普通命中先由路障吸收伤害；路障耐久耗尽后掉落，剩余伤害继续传给本体。失去路障不改变行走和啃食方式。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ConeArmorComponent` | `max_armor_health` | 370 | 路障耐久。 |
| `NormalZombieHealthComponent` | `max_health` | 270 | 僵尸本体最大生命值。 |
| `NormalZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
