class_name BoxGeometryComponent extends GeometryComponent

var half_extents: Vector3

# 裁剪前的局部框。始终以原始尺寸计算，避免连续裁剪累积误差。
var _bottom_clipped := false
var _unclipped_offset := Vector3.ZERO
var _unclipped_half_extents := Vector3.ZERO

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	half_extents = data.get("half_extents", half_extents)
	_create_shape()
	
func save() -> Dictionary:
	var data := super.save()
	data["half_extents"] = half_extents
	data["bottom_clipped"] = _bottom_clipped
	data["unclipped_offset"] = _unclipped_offset
	data["unclipped_half_extents"] = _unclipped_half_extents
	return data

func restore(data: Dictionary):
	super.restore(data)
	half_extents = data["half_extents"]
	_bottom_clipped = data.get("bottom_clipped", false)
	_unclipped_offset = data.get("unclipped_offset", Vector3.ZERO)
	_unclipped_half_extents = data.get("unclipped_half_extents", Vector3.ZERO)
	_create_shape()

## 裁掉本体局部坐标中低于 bottom_z 的部分；裁剪时机及坐标换算由调用方决定。
func clip_bottom(bottom_z: float) -> void:
	if not _bottom_clipped:
		_unclipped_offset = offset_3d
		_unclipped_half_extents = half_extents
		_bottom_clipped = true
	var top := _unclipped_offset.z + _unclipped_half_extents.z
	var bottom := maxf(_unclipped_offset.z - _unclipped_half_extents.z, bottom_z)
	bottom = minf(bottom, top - 0.02)
	offset_3d = _unclipped_offset
	half_extents = _unclipped_half_extents
	offset_3d.z = (top + bottom) * 0.5
	half_extents.z = (top - bottom) * 0.5
	(shape as BoxShape3D).size = half_extents * 2.0

## 清除裁剪，恢复原始局部框。修改基础框形状前也应先调用此方法。
func clear_clip() -> void:
	if not _bottom_clipped:
		return
	offset_3d = _unclipped_offset
	half_extents = _unclipped_half_extents
	(shape as BoxShape3D).size = half_extents * 2.0
	_bottom_clipped = false

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	super.enter_context(board)
	if _gizmo_id != -1:
		return
	var entity := get_parent()
	if not entity:
		return
	_gizmo_id = Global.gizmo_manager.add_box(
		entity,
		_get_gizmo_center,
		func(): return half_extents,
		_get_gizmo_color(),
		&"geometry",
	)

func _create_shape():
	var box_shape := BoxShape3D.new()
	box_shape.size = half_extents * 2.0
	shape = box_shape
