class_name CattailSupportComponent extends PlantSupportComponent
## 香蒲承载壳类植物；离场后为仍留在水面的壳类植物补回莲叶。

func exit_context() -> void:
	var plant := get_parent() as Plant
	var board := plant.context as Board
	if board == null or not board.is_inside_tree() or board.is_queued_for_deletion():
		return
	var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
	var point := position_comp.position_3d
	point.z = board.get_ground_z(point)
	var coord := board.coord_2d_to_grid(board.coord_3d_to_2d(point))
	# 等占格解除与当前移除操作结束，再补底座，避免重入实体树操作。
	CattailSupportComponent._restore_lilypad.call_deferred(board, coord)

static func _restore_lilypad(board: Board, coord: Vector2i) -> void:
	if not is_instance_valid(board) or not board.is_inside_tree() or board.is_queued_for_deletion():
		return
	var shell := board.get_plant(coord, &"shell")
	if shell == null or shell.is_queued_for_deletion() \
			or not GameplayQuery.is_alive(shell) or board.has_plant(coord, &"bottom") \
			or board.has_plant(coord, &"main") or not board.is_water_row(coord.y):
		return
	var lilypad := Global.entity_registry.create(&"lilypad", &"classic") as Plant
	var position_comp := Component.require_comp(lilypad, Position3DComponent) as Position3DComponent
	position_comp.position_3d = board.coord_grid_to_3d(coord.x, coord.y)
	position_comp.shadow_surface_z = board.get_ground_z(position_comp.position_3d)
	var occupancy := Component.require_comp(lilypad, GridOccupancyComponent) as GridOccupancyComponent
	occupancy.set_cells(occupancy.cells_at(coord))
	board.add_entity(lilypad)
	lilypad.place()
