# 潜水僵尸

潜水僵尸在泳池中潜行，接近植物时浮出啃食。`SnorkelZombieMovementComponent` 控制入水、潜游与上浮阶段，并调整水下碰撞区域；`SnorkelZombieHealthComponent` 处理本体生命。

## 潜行与上浮

进入水中后，移动组件把僵尸压到水面以下并缩小可命中范围。遇到要攻击的植物时切换上浮动作，随后由 `SnorkelZombieAttackComponent` 执行啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SnorkelZombieHealthComponent` | `max_health` | 270 | 本体最大生命值。 |
| `SnorkelZombieAttackComponent` | `attack_damage` | 50 | 浮出后每次啃食的伤害。 |
| `SnorkelZombieAttackComponent` | `query_box` | x: −70/80～−15/80；y: −0.15～0.15 | 啃食检测盒体；潜游时高度为 20/80，上浮后恢复到 115/80。 |
