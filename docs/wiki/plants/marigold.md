# 金盏花

金盏花周期性生产钱币。`MarigoldCoinProduceComponent` 管生产计时和钱币类型，本体 `Marigold` 管生产动画与钱币生成位置。

## 生产过程

计时结束时，组件请求播放生产动画；动画到达产币时点后才生成钱币。每次独立随机决定金币或银币，钱币随后由自身的移动组件处理掉落表现。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `Marigold` 本体 | `coin_produce_marker` | 场景中的产币标记节点 | 决定钱币出现的位置。 |
| `MarigoldCoinProduceComponent` | `create_time_range_first` | 3～12.5 秒 | 首次生产的随机等待时间。 |
| `MarigoldCoinProduceComponent` | `create_time_range_other` | 23.5～25 秒 | 后续生产的随机间隔。 |
| `MarigoldCoinProduceComponent` | `gold_chance` | 0.1 | 每次产出金币的概率；其余产出银币。 |
