# 吸金磁

吸金磁由磁力菇升级而来，自动收集场上的钱币。`GoldMagnetComponent` 负责扫描、吸取和冷却，`GoldMagnet` 本体负责吸取动画。

## 自动收集

组件定期扫描已落地的钱币，每轮最多吸取五枚。钱币被牵引到吸金磁并完成收集后，组件进入冷却，再开始下一轮扫描。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `GoldMagnetComponent` | 扫描间隔 | 0.5 秒 | 检查场上可收集钱币的频率。 |
| `GoldMagnetComponent` | 钱币最短存在时间 | 0.5 秒 | 新出现的钱币达到此时间后才可被吸取。 |
| `GoldMagnetComponent` | 单轮吸取上限 | 5 枚 | 一次动画最多处理的钱币数量。 |
| `GoldMagnetComponent` | 冷却时间 | 2～3 秒 | 一轮收集完成后的随机等待时间。 |
| `HealthComponent` | `max_health` | 300 | 植物最大生命值。 |
