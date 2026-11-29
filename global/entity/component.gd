@abstract class_name Component extends Node
## 通用组件：自身开关、禁用因素及两阶段恢复，不依赖具体玩法。

## 保存自身开关；临时 blocker 由具体状态在第二阶段重建。
var _self_enabled: bool = true
var _blockers: Dictionary[StringName, bool] = {}

## 缓存实际状态，只在变化时执行启停回调。
var _enabled: bool = true
var enabled: bool:
	get:
		return _enabled
	set(value):
		if value:
			enable()
		else:
			disable()
var _post_restore_callbacks: Array[Callable] = []


## 新建组件入树前接收配置；无需额外配置的组件沿用空实现。
func initialize(_data: Dictionary) -> void:
	pass


func enable() -> void:
	_self_enabled = true
	_refresh_enabled_state()

func disable() -> void:
	_self_enabled = false
	_refresh_enabled_state()

## 添加或移除一个具名的临时阻塞来源。
func set_blocked(source: StringName, blocked: bool) -> void:
	if blocked:
		_blockers[source] = true
	else:
		_blockers.erase(source)
	_refresh_enabled_state()

func is_blocked_by(source: StringName) -> bool:
	return _blockers.has(source)

func is_enabled_requested() -> bool:
	return _self_enabled

## 存档重建发生在入树前，不应在此时触发 Timer、RID 等运行时副作用。
func restore_enabled_state(value: bool) -> void:
	_self_enabled = value
	_enabled = value and _blockers.is_empty()

func _refresh_enabled_state() -> void:
	var next_enabled := _self_enabled and _blockers.is_empty()
	if next_enabled == _enabled:
		return
	_enabled = next_enabled
	if _enabled:
		_on_enabled()
	else:
		_on_disabled()

func _on_enabled() -> void:
	pass

func _on_disabled() -> void:
	pass

func save() -> Dictionary:
	return {}

## 恢复组件自身的纯数据状态。
func restore(_data: Dictionary) -> void:
	pass

## 追加第二阶段恢复操作。父类与子类可在各自 restore() 中依次注册，闭包可
## 直接捕获局部数据，无需为跨阶段传值增加临时成员。
func add_post_restore(callback: Callable) -> void:
	if not callback.is_valid():
		push_error("%s 注册了无效的读档后回调。" % get_script().resource_path)
		return
	_post_restore_callbacks.append(callback)

## 框架入口；业务组件只应调用 add_post_restore()，不要覆写此方法。
func run_post_restore(context: RestoreContext) -> void:
	var callbacks := _post_restore_callbacks
	_post_restore_callbacks = []
	for callback in callbacks:
		callback.call(context)

## 实体入树并设置 context 后调用；依赖运行上下文的初始化放在这里，
## _ready() 仅准备节点自身，此时不保证实体已进入上下文。
func enter_context(_context: Node) -> void:
	pass

func exit_context() -> void:
	pass

static func get_comp(node: Node, component_type) -> Component:
	for child in node.get_children():
		if is_instance_of(child, component_type):
			return child as Component
	return null

## 获取场景契约中必定存在的组件。缺失时立即暴露场景配置错误，调用方无需重复判空。
static func require_comp(node: Node, component_type) -> Component:
	var required_comp := get_comp(node, component_type)
	assert(required_comp != null, "%s 缺少所需组件 %s。" % [node.name, component_type])
	return required_comp

static func remove_all_components(node: Node) -> void:
	for child in node.get_children():
		if child is Component:
			child.free()
