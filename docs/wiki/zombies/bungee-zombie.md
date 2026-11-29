# 蹦极僵尸

蹦极僵尸从场地上方下降，抓走植物或运送其他僵尸。`BungeeZombieComponent` 管选格、绳索、下降、抓取和上升，`BungeeZombieHealthComponent` 管自身生命。

## 抓取与投送

偷取模式会在目标格选择可抓植物，落下后将其带离；投送模式则携带指定僵尸，到目标位置时放下。叶子保护伞可在防护范围内弹开下降的蹦极僵尸。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `BungeeZombieComponent` | `start_height` | 3000 像素 | 入场时的绳索起始高度。 |
| `BungeeZombieComponent` | `drop_speed` | 800 像素/秒 | 下降速度。 |
| `BungeeZombieComponent` | `raise_speed` | 800 像素/秒 | 上升速度。 |
| `BungeeZombieHealthComponent` | `max_health` | 450 | 本体最大生命值。 |
