# 项目架构

项目基于 Godot 4.6。公共框架位于 `global/`，默认游戏内容由 `vanilla/` 下的内置 Mod 提供。

## 启动流程

1. Godot 从 `project.godot` 加载自动加载节点 `Global`，入口是 `global/global_manager.gd`。
2. `Global` 先初始化设置、场景、UI、音频和公共注册表，再由 `ModManager` 发现并激活 Mod。
3. `vanilla/mod_manifest.yaml` 指定 `vanilla/entry.gd` 为入口。其 `activate()` 注册原版设置、UI、场景和音频，然后创建并初始化 `Global.game`。

## 模块职责

| 位置 | 职责 |
| --- | --- |
| `global/` | 场景切换、面板、设置、音频、 Mod 生命周期和实体组件系统 |
| `vanilla/core/` | 游戏层的内容装配、关卡切换、卡牌目录、玩家档案和局内存档 |
| `vanilla/level/` | 关卡定义、运行实例和玩法规则 |
| `vanilla/entities/`、`vanilla/components/` | 玩法相关的具体实体，以及生命、移动、攻击等共用行为 |

## 关卡与战斗

`LevelManager` 管理当前运行的关卡，`Global.game.level` 可读取该实例。只有当前实例属于 `LawnBattleLevel` 时，`Global.game.battle` 才有值。