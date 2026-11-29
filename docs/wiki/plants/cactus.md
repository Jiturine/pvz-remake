# 仙人掌

仙人掌可以在低位与高位之间切换，用尖刺攻击不同高度的目标。`CactusAttackComponent` 管两套高度的索敌、形态切换请求和发射，本体 `Cactus` 管升高与降低动画。

## 高低位攻击

组件同时检查低位和高位目标；只要存在低位无法命中、只有高位才能命中的目标，就升高并保持高位攻击。范围内不再有这种目标时才降回低位；高低位都能命中的普通目标优先使用低位。切换动画结束后将攻击计时设为 0.01 秒，尽快再次检测。射击动画到达出膛时点后，组件按当前高度生成尖刺；索敌盒体的厚度会从尖刺实际碰撞半径读取。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `CactusAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击检测的随机间隔。 |
| `CactusAttackComponent` | `LOW_SHOT_HEIGHT` | `36/80` 场地单位 | 低位出膛与索敌高度。 |
| `CactusAttackComponent` | `query_box` | 前方 x: 0～100；中心高度为 `LOW_SHOT_HEIGHT` | 索敌厚度按实际尖刺半径更新，查询时还会按坡面和场地边界缩短。 |
| `CactusAttackComponent` | `HIGH_SHOT_HEIGHT` | `107/80` 场地单位 | 高位出膛与索敌高度。 |
| `CactusAttackComponent` | `projectile_speed` | 4.1625 格/秒 | 尖刺投射物的飞行速度。 |
| `CactusAttackComponent` | `attack_damage` | 20 | 尖刺的基础伤害。 |
