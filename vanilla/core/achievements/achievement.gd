class_name Achievement extends Resource
## 成就的相关信息

## 成就的唯一标识符
@export var id: StringName

## 成就名
@export var title: String

## 成就描述
@export_multiline var description: String

## 可选缩略图，支持独立纹理或 AtlasTexture。
@export var thumbnail: Texture2D
