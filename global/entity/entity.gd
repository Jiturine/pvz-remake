class_name Entity extends Node2D
## 通用二维实体：身份、标签、组件存档及两阶段恢复。

var entity_id: StringName

var category: StringName

## 所属运行上下文由外层场景提供，不依赖具体场景类型。
var context: Node

## 存档中的实体实例标识；区别于表示实体类型的 [member entity_id]。
## 采用独立递增计数，不消耗游戏随机数；恢复时推进计数，防止新实体重号。
var persistent_id: int = 0
static var _next_persistent_id: int = 1

## 保留读档中的实例标识，即使对应 Mod 暂未安装也不让新实体占用该编号。
static func reserve_persistent_id(value: int) -> void:
	_next_persistent_id = maxi(_next_persistent_id, value + 1)

## 获取或分配实例标识，可在节点进入场景树之前调用。
func ensure_persistent_id() -> int:
	if persistent_id == 0:
		persistent_id = _next_persistent_id
		_next_persistent_id += 1
	return persistent_id

## 从 restore() 开始到 run_post_restore() 结束保持为 true，让 _ready() 避免
## 重新随机化或启动一套“新实体”计时器。
var is_restoring: bool = false

## 跨实体类型查询的轻量能力与交互状态。
@export var tags: Dictionary[StringName, Variant] = {}

## 无法创建的组件原始存档，仅用于再次保存时保留缺失 Mod 的数据。
## 不代表可运行组件；安装 Mod 后需重新读档才能重建。
var retained_component_data: Array[Dictionary] = []

var _post_restore_callbacks: Array[Callable] = []

## 返回实体是否声明了指定的交互能力或状态。
func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


## 获取标签值；标签不存在时返回默认值。
func get_tag(tag: StringName, default_value: Variant = null) -> Variant:
	return tags.get(tag, default_value)

## 添加或更新运行时交互状态，容器值与调用方独立。
func add_tag(tag: StringName, value: Variant = true) -> void:
	if not tag.is_empty():
		tags[tag] = value.duplicate(true) if value is Dictionary or value is Array else value


## 批量添加运行时交互状态。
func add_tags(new_tags: Dictionary) -> void:
	for tag in new_tags:
		add_tag(StringName(tag), new_tags[tag])


## 移除一个运行时交互状态。
func remove_tag(tag: StringName) -> void:
	tags.erase(tag)


## 使用实体目录或快照提供的标签集合替换现有值。
func set_tags(new_tags: Dictionary) -> void:
	var copied := new_tags.duplicate(true)
	tags.clear()
	add_tags(copied)

## 收集所有 Component 运行时状态，用于存档
func save() -> Dictionary:
	return {
		"persistent_id": ensure_persistent_id(),
		"position": position,
		"rotation": rotation,
		"scale": scale,
		"modulate": modulate,
		"z_index": z_index,
		"tags": tags.duplicate(true),
		"components": EntitySerializer.save_components(self),
	}

## 从状态数据动态重建所有 Component
func restore(data: Dictionary) -> void:
	is_restoring = true
	persistent_id = data.get("persistent_id", 0)
	reserve_persistent_id(persistent_id)
	position = data.get("position", position)
	rotation = data.get("rotation", rotation)
	scale = data.get("scale", scale)
	modulate = data.get("modulate", modulate)
	z_index = data.get("z_index", z_index)
	set_tags(data.get("tags", tags))
	EntitySerializer.restore_components(self, data.get("components", []))

## 追加本 Entity 的第二阶段恢复操作，按父类到子类的注册顺序执行。
func add_post_restore(callback: Callable) -> void:
	if not callback.is_valid():
		push_error("%s 注册了无效的读档后回调。" % get_script().resource_path)
		return
	_post_restore_callbacks.append(callback)

## 所有实体进入节点树后由关卡统一调用。组件和嵌套实体先完成关联，
## 再执行 Entity 自身依赖跨实体引用或入树状态的回调。
func run_post_restore(context: RestoreContext) -> void:
	for child in get_children():
		if child is Component:
			(child as Component).run_post_restore(context)
	# 嵌套实体随父实体恢复，不需要出现在外层容器清单中。
	for child in get_children():
		if child is Entity:
			(child as Entity).run_post_restore(context)
	var callbacks := _post_restore_callbacks
	_post_restore_callbacks = []
	for callback in callbacks:
		callback.call(context)
	is_restoring = false

func enter_context(value: Node) -> void:
	if context == value:
		return
	context = value
	for child in get_children():
		if child is Component:
			(child as Component).enter_context(value)

## 组件退出期间仍可读取 context，所有退出回调完成后再清空。
func exit_context() -> void:
	if context == null:
		return
	for child in get_children():
		if child is Component:
			(child as Component).exit_context()
	context = null
