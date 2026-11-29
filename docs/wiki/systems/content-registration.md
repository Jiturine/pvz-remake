# 内容注册

原版内容由 `vanilla/core/game_manager.gd` 中的 `GameManager.initialize()` 按依赖顺序装配。组件与状态早于实体注册，卡牌、图鉴和关卡随后接入。

## 注册入口

| 内容 | 原版代码入口 |
| --- | --- |
| 可序列化的组件与状态 | `_register_components_and_statuses()` |
| 植物、僵尸、弹射物和共享实体 | `_register_entities()` 下对应的分类方法 |
| 卡牌 | `_register_cards()` |
| 图鉴 | `_register_almanac()`，读取 `vanilla/global/ui/almanac/almanac_zh_cn.yaml` |
| 关卡 | `_register_levels()` |

## 内容标识

实体 ID、卡牌 ID 和图鉴条目 ID 分属不同目录。图鉴条目通过 `entity_id` 指向预览实体，植物条目还可以通过 `card_id` 关联卡牌。更改已经写入存档的实体或组件 ID 时，需要检查旧存档的恢复路径。

## 接入一个植物

1. 在植物目录准备场景和行为组件。在原版植物注册方法中参考同类实体，配置占地、生命、Geometry 和专属行为。
2. 将需要保存的组件注册到 `ComponentRegistry`。如果植物需要选卡或图鉴展示，分别接入卡牌目录和图鉴 YAML。
3. 从实际玩法入口检查种植、行为和移除。有持续状态时，在状态中途保存并恢复一次。提供图鉴或花园展示时，也从对应入口检查装配。

装配与恢复的具体时机见[实体与组件](./entity-components.md)。
