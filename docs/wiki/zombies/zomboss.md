# 僵王博士

僵王博士是关卡首领。`ZombossComponent` 统筹召唤僵尸、踩踏、蹦极支援和火冰球攻击，`ZombossHealthComponent` 管首领生命；本体按行动阶段切换动画和头部受击区域。

## 首领行动

组件按当前阶段选择攻击：召唤僵尸推进、以机械脚或房车压毁植物、放出蹦极僵尸，或吐出火球与冰球。头部显露时才开放相应受击区域；受击与寒冷效果由首领组件和生命组件共同处理。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `ZombossComponent` | `summon_time_left` | 5 秒 | 初次召唤行动前的计时。 |
| `ZombossComponent` | `head_time_left` | 50 秒 | 初次头部行动的计时。 |
| `ZombossHealthComponent` | `max_health` | 40000 | 首领最大生命值。 |
