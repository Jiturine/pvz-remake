# 普通僵尸

普通僵尸沿所在行前进，遇到可攻击植物后停下啃食。`NormalZombieMovementComponent` 根据行走动画的地面位移推进位置，`NormalZombieAttackComponent` 负责寻找植物和结算啃食，`NormalZombieHealthComponent` 管生命及断肢阶段。

## 行走与啃食

移动组件把行走动画中的地面轨道转换成场地位移，也处理泳池出入水。啃食组件在前方盒体中选择植物，动画到达咬合时点后才扣除目标生命；目标消失后继续前进。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `NormalZombieMovementComponent` | 目标行走速度 | 0.135125～0.217375 格/秒 | 每只普通僵尸随机选取的地面速度。 |
| `NormalZombieAttackComponent` | `attack_damage` | 50 | 每次啃食的伤害。 |
| `NormalZombieAttackComponent` | `query_box` | 根据攻击矩形及角色根节点偏移初始化 | 相对僵尸的三维啃食区域；通用基类负责查询、重叠判定和调试线框，各具体攻击组件提供自己的范围。 |
| `NormalZombieHealthComponent` | `max_health` | 270 | 僵尸本体最大生命值。 |

## 鸭子救生圈僵尸

鸭子救生圈僵尸是普通僵尸家族在水路中的表现，使用普通、路障或铁桶僵尸的实体与对应防具。水面裁剪、泳圈和游泳动作由同一套入水逻辑处理；图鉴使用独立的救生圈预览场景，不另注册一种战斗实体。
