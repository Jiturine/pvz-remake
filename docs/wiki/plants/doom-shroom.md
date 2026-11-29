# 毁灭菇

毁灭菇在清醒后引爆，对大范围敌人造成灰烬伤害，并在自身格位留下弹坑。`DoomShroomComponent` 管引信、伤害和弹坑，本体 `DoomShroom` 管爆炸动画与睡眠状态。

## 爆炸过程

清醒且处于空闲状态时，组件启动引信和爆炸动画；睡眠期间不触发。引信结束后，它以自身位置为中心查询敌方目标，逐个结算灰烬伤害，并生成爆炸效果。随后清除自身格位上的植物，创建弹坑。`DoomShroomHealthComponent` 会忽略清醒时受到的啃食伤害；睡眠时仍可被啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `DoomShroomComponent` | `fuse_duration` | 1 秒 | 开始爆炸动画后到结算伤害的时间。 |
| `DoomShroomComponent` | `blast_radius` | `250/80` 场地单位 | 三维球形爆炸查询半径。 |
| `DoomShroomComponent` | `damage` | 1800 | 范围内每个敌人受到的灰烬伤害。 |
