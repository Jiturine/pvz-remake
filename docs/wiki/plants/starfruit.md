# 杨桃

杨桃一次向五个方向发射星星。`starfruit_attack_component.gd` 中的 `StarFruitAttackComponent` 管多方向索敌和投射物生成，本体 `StarFruit` 管射击动画。

## 五方向发射

攻击计时结束时，组件检查五条弹道是否有可攻击目标；任意方向有目标就请求射击动画。动画到达发射时点后，它向左、上、下及右上、右下五个方向各生成一颗星星。因此触发条件是至少一个方向有目标，发射结果仍是五个方向同时出弹。

星星出生点分别对齐场景中的五个 `Marker2D`。左侧 marker 相对植物锚点的屏幕高度决定五颗星共用的 3D 高度；其他 marker 的屏幕纵向差异换算为战场行坐标，不改变弹体高度。索敌使用目标的 3D Geometry 中心，按战场投影比例判断五个方向；同排左侧目标另有直接触发规则。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `StarFruitAttackComponent` | `DIRECTIONS` | 左、上、下、右上、右下 | 五颗星星的屏幕投射方向。 |
| `StarFruitAttackComponent` | `LINE_HALF_WIDTH_PX` | 35 像素 | 触发射击时每条方向线的检测半宽。 |
| `StarFruitAttackComponent` | `projectile_speed` | 333/80 场地单位/秒 | 星星的三维移动速度；方向按屏幕投影换算。 |
| `StarFruitAttackComponent` | `attack_damage` | 20 | 每颗星星的基础伤害。 |
