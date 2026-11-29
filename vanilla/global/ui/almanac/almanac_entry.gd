class_name AlmanacEntry extends Resource
## 图鉴的一个独立条目，对应一篇独立文章

## 条目的唯一标识符
@export var entry_id: StringName

## 条目名
@export var display_name: String

## 条目别名
@export var aliases: Array[String] = []

## 条目标签
@export var tags: Array[String] = []

## 详情顶部的概要
@export_multiline var summary: String

## 由内容提供者填写，供来源显示和按提供者清理使用，与 entry_id 独立。
var provider_id: StringName

## 目录中的排序权重。相同权重按完整 entry_id 排序。
@export var order := 0

## 详情界面正文
var sections: Array[AlmanacSection] = []

## 可选的纯查询回调，接收当前 PlayerProfile 并返回是否开放；空回调默认开放。
## 由内容提供者在 register_entry 前配置，不从 YAML 执行代码。
var unlock_rule: Callable

@export_group("预览前景")
## 图片或场景，与 entity_id 互斥
@export var preview: Resource
## 预览实体的id，与 preview 互斥
@export var entity_id: StringName
@export var preview_offset := Vector2.ZERO
@export var preview_scale := Vector2.ONE

@export_group("预览背景")
## 图片或场景，与 background_entity_id 互斥
@export var preview_background: Resource
## 预览背景实体的id，与 preview_background 互斥
@export var background_entity_id: StringName
@export var background_offset := Vector2.ZERO
@export var background_scale := Vector2.ONE

func is_unlocked() -> bool:
	if unlock_rule.is_null():
		return true
	var profile := Global.game.player_manager.current_profile
	if profile != null and profile.almanac_unlock_all:
		return true
	return unlock_rule.is_valid() and bool(unlock_rule.call(profile))

func validate() -> String:
	if entry_id.is_empty() or display_name.is_empty():
		return "entry_id 和 display_name 不能为空"
	for pair in [[preview, entity_id], [preview_background, background_entity_id]]:
		var error := _validate_preview(pair[0], pair[1])
		if not error.is_empty():
			return error
	return ""

## 创建并挂载前景
func create_preview(parent: Node) -> Node:
	var instance: Node
	if preview is PackedScene:
		instance = preview.instantiate()
	elif preview is Texture2D:
		var image := Sprite2D.new()
		image.texture = preview
		instance = image
	elif not entity_id.is_empty():
		instance = Global.entity_registry.create_without_components(entity_id)
	else:
		return null
	parent.add_child(instance)
	instance.position = preview_offset
	instance.scale = preview_scale
	instance.process_mode = Node.PROCESS_MODE_ALWAYS
	if instance.has_method(&"setup_almanac_preview"):
		instance.call(&"setup_almanac_preview")
	return instance

## 创建并挂载背景
func create_background(parent: Control) -> Node:
	var instance: Node
	if preview_background is PackedScene:
		instance = preview_background.instantiate()
	elif preview_background is Texture2D:
		var image := TextureRect.new()
		image.texture = preview_background
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		instance = image
	elif not background_entity_id.is_empty():
		instance = Global.entity_registry.create_without_components(background_entity_id)
	else:
		return null
	parent.add_child(instance)
	if instance is Control:
		instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		instance.position += background_offset
	else:
		instance.position = parent.size * 0.5 + background_offset
	instance.scale = background_scale
	instance.process_mode = Node.PROCESS_MODE_ALWAYS
	if instance.has_method(&"setup_almanac_preview"):
		instance.call(&"setup_almanac_preview")
	return instance


# 校验序列化场景类型，不实例化 Mod 场景或执行脚本。
func _validate_preview(resource: Resource, id: StringName) -> String:
	if resource == null:
		return ""
	if not id.is_empty():
		return "同一预览层不能同时填写资源和 entity_id"
	if resource is Texture2D:
		return ""
	if not resource is PackedScene:
		return "预览必须引用图片或 PackedScene"
	var state: SceneState = resource.get_state()
	while state != null and state.get_node_count() > 0 and state.get_node_type(0).is_empty():
		state = state.get_base_scene_state()
	if state == null or state.get_node_count() == 0:
		return "预览场景缺少根节点"
	var type: StringName = state.get_node_type(0)
	if not ClassDB.is_parent_class(type, &"Node2D") and not ClassDB.is_parent_class(type, &"Control"):
		return "预览场景根节点必须继承 Node2D 或 Control"
	return ""
