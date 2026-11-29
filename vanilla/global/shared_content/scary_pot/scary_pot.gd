class_name ScaryPot extends Entity
## 砸罐子中的单个花瓶

## 罐身被点击时触发
signal body_clicked

## 罐子实际包含的内容类别
enum ContentKind { SEED, ZOMBIE }

## 罐面透露内容的方式
enum VisualKind { QUESTION, LEAF, ZOMBIE }

## 罐子后半层；透明罐先绘制它，再绘制内容
@export var pot_back: Sprite2D
## 透明内容的挂载点
@export var content_marker: Marker2D
## 罐子前半层
@export var pot_front: Sprite2D
## 鼠标悬停时叠加绘制的高亮层
@export var pot_highlight: Sprite2D
## 锤子动画使用的语义位置
@export var hammer_marker: Marker2D
## 破碎粒子使用的语义位置
@export var shatter_marker: Marker2D
## 种子包从罐中弹出时使用的语义位置
@export var content_drop_marker: Marker2D

## 所在棋盘格
var grid_coord := Vector2i.ZERO
## 内容类别
var content_kind := ContentKind.SEED
## 植物卡牌或僵尸实体 ID
var content_id: StringName
## 当前罐面类别
var visual_kind := VisualKind.QUESTION
## 是否透视罐内内容；与罐面的绿叶或僵尸标记独立。
var content_revealed := false
## 是否已开罐
var opening := false

var _content_visual: Node
var _transparency_tween: Tween

## 在加入场地前配置罐子内容。
func setup(
		coord: Vector2i,
		kind: ContentKind,
		value: StringName,
		visual := VisualKind.QUESTION,
) -> void:
	grid_coord = coord
	content_kind = kind
	content_id = value
	visual_kind = visual

func _ready() -> void:
	_refresh_visual()

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"grid_coord": grid_coord,
		"content_kind": content_kind,
		"content_id": content_id,
		"visual_kind": visual_kind,
		"content_revealed": content_revealed,
		"opening": opening,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	grid_coord = data.get("grid_coord", Vector2i.ZERO)
	content_kind = data.get("content_kind", ContentKind.SEED)
	content_id = StringName(data.get("content_id", &""))
	visual_kind = data.get("visual_kind", VisualKind.QUESTION)
	content_revealed = data.get("content_revealed", false)
	opening = false

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	super.enter_context(board)
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	z_as_relative = false
	z_index = floori(position_comp.position_3d.y) * Position3DComponent.DEPTH_LAYER_STRIDE - 1

## 返回锤子场景应放置的世界坐标
func get_hammer_position() -> Vector2:
	return hammer_marker.global_position

## 返回破碎粒子应放置的世界坐标
func get_shatter_position() -> Vector2:
	return shatter_marker.global_position

## 返回罐中内容掉落的世界坐标
func get_content_drop_position() -> Vector2:
	return content_drop_marker.global_position

## 切换罐面类别并重建对应的透明内容外观
func set_visual_kind(value: VisualKind) -> void:
	visual_kind = value
	if is_node_ready():
		_refresh_visual()

## 显式控制透视，不因罐面标记而自动显示内容。
func set_content_revealed(value: bool) -> void:
	content_revealed = value
	if is_node_ready():
		_refresh_visual()

## 鼠标悬停高亮
func set_highlighted(value: bool) -> void:
	pot_highlight.visible = value

func _refresh_visual() -> void:
	if _transparency_tween != null and _transparency_tween.is_valid():
		_transparency_tween.kill()
	pot_back.frame = visual_kind
	pot_front.frame = visual_kind + 3
	pot_highlight.frame = visual_kind + 3
	var transparent := content_revealed
	pot_back.visible = transparent
	pot_front.visible = true
	var target_alpha := 58.0 / 255.0 if transparent else 1.0
	pot_front.self_modulate.a = target_alpha
	if transparent and not is_restoring:
		pot_front.self_modulate.a = 1.0
		_transparency_tween = create_tween()
		_transparency_tween.tween_property(
			pot_front, "self_modulate:a", target_alpha, 0.5,
		)
	pot_highlight.self_modulate.a = 58.0 / 255.0 if transparent else 196.0 / 255.0
	_clear_content_visual()
	if transparent:
		_create_content_visual()

func _create_content_visual() -> void:
	if content_kind == ContentKind.SEED:
		var card := Global.game.card_manager.create_plant_card(
			content_id, &"classic",
		)
		_content_visual = card
		content_marker.add_child(card)
		card.scale = Vector2.ONE * 0.7
		card.position = pot_front.position - content_marker.position \
			- (card.background.position + card.background.size * 0.5) * card.scale
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for control: Control in card.find_children("*", "Control", true, false):
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.cost_node.hide()
		card.cool_down_bar.hide()
		return
	var zombie := Global.entity_registry.create_without_components(content_id) as Zombie
	_content_visual = zombie
	content_marker.add_child(zombie)
	zombie.position = Vector2.ZERO
	zombie.scale = Vector2.ONE * 0.4
	zombie.setup_preview()
	if zombie.shadow:
		zombie.shadow.hide()

func _clear_content_visual() -> void:
	if is_instance_valid(_content_visual):
		_content_visual.queue_free()
	_content_visual = null

func _on_body_clicked() -> void:
	body_clicked.emit()
