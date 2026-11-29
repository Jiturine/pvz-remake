# 撑杆僵尸

撑杆僵尸先快速前进，遇到植物尝试跃过；跳跃后改为普通步行。`PoleVaultingZombieMovementComponent` 负责检测目标、跳跃轨迹、落点及阶段切换，`PoleVaultingZombieAttackComponent` 负责跳跃后的啃食。

## 撑杆跳

移动组件检测前方植物后启动跳跃动画，并在空中调整碰撞范围。高坚果会阻断跳跃，使僵尸落在其前方；撑杆用掉后按较慢速度继续前进、啃食。

## 主要参数

| 所属 | 参数 | 默认值 | 作用 |
| --- | --- | --- | --- |
| `PoleVaultingZombieMovementComponent` | `speed_range` | 0.38775～0.3995 格/秒 | 撑杆尚在时的随机地面移动速度。 |
| `PoleVaultingZombieMovementComponent` | `post_vault_speed_range` | 0.135125～0.217375 格/秒 | 跳跃后的随机地面移动速度。 |

| `PoleVaultingZombieHealthComponent` | `max_health` | 500 | 本体最大生命值。 |
