# 读报僵尸

读报僵尸持报纸前进。`NewspaperShieldComponent` 管报纸耐久，`NewspaperZombieComponent` 管报纸丢失后的惊讶和狂暴阶段，`NewspaperZombieMovementComponent` 根据阶段改变行走速度。

## 报纸破损

报纸作为前置盾牌先承受可被其拦截的伤害。报纸耗尽后，僵尸播放惊讶动作，随后进入较快的行走状态；啃食仍由 `NewspaperZombieAttackComponent` 结算。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `NewspaperShieldComponent` | `max_armor_health` | 150 | 报纸耐久。 |
| `NewspaperZombieComponent` | `mad_speed_range` | 0.522875～0.534625 格/秒 | 报纸丢失后的随机地面移动速度。 |
| `NewspaperZombieHealthComponent` | `max_health` | 270 | 僵尸本体最大生命值。 |
| `NewspaperZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
