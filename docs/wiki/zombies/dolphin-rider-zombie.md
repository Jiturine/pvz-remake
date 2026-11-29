# 海豚骑士僵尸

海豚骑士僵尸在泳池中骑海豚快速前进，遇到植物时尝试跳过。`DolphinRiderZombieMovementComponent` 管入水、骑行、跳跃和失去海豚后的游泳阶段；`DolphinRiderZombieHealthComponent` 管生命值。

## 越过植物

骑行阶段检测前方植物后开始跃起，落地后改用较慢的游泳速度。高坚果会阻挡跳跃，使其留在障碍前；不能越过目标时转入普通啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `DolphinRiderZombieMovementComponent` | `speed_range` | 0.522875～0.534625 格/秒 | 骑海豚时的随机地面移动速度。 |
| `DolphinRiderZombieMovementComponent` | `slow_speed_range` | 0.135125～0.217375 格/秒 | 跳跃后的随机地面移动速度。 |
| `DolphinRiderZombieMovementComponent` | `jump_distance` | 1.175 格 | 跳跃的水平距离。 |
| `DolphinRiderZombieMovementComponent` | `jump_query_box` | 中心 `(-59/80, 0, 110/160)`；半边长 `(70/160, 0.15, 110/160)` | 随僵尸朝向转换的跃障检测范围。 |
| `DolphinRiderZombieHealthComponent` | `max_health` | 500 | 本体最大生命值。 |
