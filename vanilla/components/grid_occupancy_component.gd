class_name GridOccupancyComponent extends Component
## 植物的逻辑占格的组件

## 装配时指定的相对格位
@export var footprint: Array[Dictionary] = [
	{"offset": Vector2i.ZERO, "slot": &"main"}
]:
	set(value):
		footprint = value.duplicate(true)

## 占据的所有格子，每项为 
## "coord": Vector2i(列, 行),
## "slot": StringName 区分同格内的槽位
var cells: Array[Dictionary] = []

func save() -> Dictionary:
	return {"cells": cells.duplicate(true)}

func restore(data: Dictionary) -> void:
	cells.assign(data.get("cells", []))

func enter_context(_context: Node) -> void:
	set_cells(cells)

func exit_context() -> void:
	var entity := get_parent() as Entity
	var board := entity.context as Board
	if is_instance_valid(board):
		board.unregister_grid_entity(entity)

func has_valid_footprint() -> bool:
	for cell in footprint:
		var slot: Variant = cell.get("slot")
		if not cell.get("offset") is Vector2i or not (slot is StringName or slot is String) or slot.is_empty():
			return false
	return true

func cells_at(anchor: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell in footprint:
		result.append({"coord": anchor + cell.offset, "slot": cell.slot})
	return result

## 整体替换占格；格位无效或冲突时报告错误并保留原占格。
func set_cells(value: Array[Dictionary]) -> void:
	var entity := get_parent() as Entity
	var board := entity.context as Board
	if board != null and not board.can_register_cells(entity, value):
		push_error("GridOccupancyComponent: 实体 '%s' 无法设置占格，格位无效或冲突：%s。" % [entity.entity_id, value])
		return
	if board != null:
		board.unregister_grid_entity(entity)
	cells = value.duplicate(true)
	if board != null:
		for cell in cells:
			board.register_grid_entity(entity, cell.coord, cell.slot)
