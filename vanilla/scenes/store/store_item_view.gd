class_name StoreItemView extends Control
## 货车中的单个商品格

## 商品点击时触发
signal pressed(item_id: StringName)

## 鼠标悬停在商品时触发
signal hovered(item_id: StringName)

## 鼠标移出商品时触发。
signal unhovered(item_id: StringName)

## 商品用于响应鼠标事件的按钮
@export var button: Button

## 商品可视化场景的根节点
@export var visual_root: Control

## 商品价格标签
@export var price_label: Label

## 商品状态标签
@export var state_label: Label

var item_id: StringName

var _visual: Node

func setup(
		item: StoreManager.Item,
		cost: int,
		available: bool,
		sold_out: bool,
	) -> void:
	item_id = item.id
	price_label.text = "$%d" % cost
	state_label.text = "卖光了" if sold_out else \
					   "即将出现" if not available else ""
	button.disabled = sold_out or not available
	_set_visual(item.scene)

func _set_visual(scene: PackedScene) -> void:
	if is_instance_valid(_visual):
		visual_root.remove_child(_visual)
		_visual.queue_free()
	_visual = null
	if scene == null:
		return
	_visual = scene.instantiate()
	visual_root.add_child(_visual)
	_ignore_visual_input(_visual)

func _ignore_visual_input(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_visual_input(child)

func _on_pressed():
	pressed.emit(item_id)
	
func _on_hovered():
	visual_root.modulate = Color(1.3, 1.3, 1.3, 1.0)
	hovered.emit(item_id)
	
func _on_exited():
	visual_root.modulate = Color.WHITE
	unhovered.emit(item_id)
