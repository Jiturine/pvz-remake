# 海蘑菇

海蘑菇可直接种在水路，向前方短距离发射孢子。`SeaShroomAttackComponent` 管短程索敌与射击，`SeaShroomComponent` 管随水面变化的位置高度，本体 `SeaShroom` 管动画和枪口位置。

## 水面与射击

海蘑菇的三维高度持续跟随所在水格的浮动高度。清醒时，攻击组件按计时周期查询前方短程目标；有目标才播放射击动画，在出膛时点生成孢子弹。睡眠时攻击组件被阻断。海蘑菇与小喷菇射程和弹道相同，但不生成小喷菇的枪口喷射效果。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `SeaShroomAttackComponent` | `attack_cd_range` | 1.36～1.5 秒 | 后续攻击检测的随机间隔。 |
| `SeaShroomAttackComponent` | `query_box` | x: 20/80～250/80、y: −0.4～0.4、z: 0～0.7 | 使用 `BoxRange3D.from_axis_ranges()` 定义相对植物的三维范围，查询时转换到世界坐标。 |
| `SeaShroomAttackComponent` | `projectile_speed` | `333/80` 格/秒 | 孢子弹的飞行速度。 |
| `SeaShroomAttackComponent` | `attack_damage` | 20 | 每颗孢子弹的基础伤害。 |
