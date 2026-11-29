# 铁桶僵尸

铁桶僵尸在普通僵尸基础上增加铁桶。`BucketArmorComponent` 保存铁桶耐久，`ArmorMagnetizableComponent` 使铁桶可被磁力菇吸走；本体生命、移动和啃食分别由普通僵尸组件处理。

## 铁桶防护

铁桶先吸收进入头部防具层的伤害，破损时更新外观，耐久耗尽后掉落。磁力菇吸走铁桶也会使本体暴露，僵尸仍按原有方式前进和啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `BucketArmorComponent` | `max_armor_health` | 1100 | 铁桶耐久。 |
| `NormalZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
| `NormalZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
