class_name Ladder extends Entity
## 场景中的梯子

@onready var sprite: Sprite2D = $Sprite2D

var grid_coord := Vector2i(-1, -1)

func enter_context(value: Node) -> void:
	var board := value as Board
	if board == null or grid_coord.x < 0 or grid_coord.y < 0:
		super.enter_context(value)
		return

	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent
	# 梯子固定在格内，逻辑坐标与底部中心的绘制坐标分别保留。
	position_comp.sync_visual_position = false
	super.enter_context(value)

	var cell_anchor := board.coord_grid_to_3d(grid_coord.x, grid_coord.y)
	var cell_top_left := Vector3(grid_coord.x, grid_coord.y, 0.0)
	cell_top_left.z = board.get_ground_z(cell_top_left)
	# 原版给出贴图左上角，用 Sprite2D 的变换反推场景根节点的位置。
	var image_top_left := board.coord_3d_to_2d(cell_top_left) + Vector2(25.0, -4.0)
	global_position = image_top_left - global_transform.basis_xform(sprite.position)
	# 保持行间遮挡顺序，并把梯子提到同排植物前景之前。
	z_index = Position3DComponent.calculate_render_z_index(cell_anchor) + 1

func save() -> Dictionary:
	var data := super.save()
	data["grid_coord"] = grid_coord
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	grid_coord = data.get("grid_coord", grid_coord)
