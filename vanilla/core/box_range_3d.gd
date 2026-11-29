class_name BoxRange3D extends RefCounted
## 以局部坐标保存轴对齐盒体；位置是最小角点，size 是完整边长。

var bounds: AABB


static func from_center_half_extents(center: Vector3, half_extents: Vector3) -> BoxRange3D:
	return _from_bounds(AABB(center - half_extents, half_extents * 2.0))


static func from_axis_ranges(x_min: float, x_max: float, y_min: float, y_max: float,
		z_min: float, z_max: float) -> BoxRange3D:
	assert(x_min <= x_max and y_min <= y_max and z_min <= z_max)
	return _from_bounds(AABB(
		Vector3(x_min, y_min, z_min),
		Vector3(x_max - x_min, y_max - y_min, z_max - z_min),
	))


static func _from_bounds(value: AABB) -> BoxRange3D:
	var result := BoxRange3D.new()
	result.bounds = value
	return result


func get_center() -> Vector3:
	return bounds.get_center()


func get_half_extents() -> Vector3:
	return bounds.size * 0.5


## 保持左边界不变，将局部 X 正方向的右边界延长。
func extended_x_positive(distance: float) -> BoxRange3D:
	assert(distance >= 0.0)
	return _from_bounds(AABB(bounds.position, bounds.size + Vector3(distance, 0.0, 0.0)))


## 将局部范围放到世界坐标；mirror_x 用于角色朝向反转。
func to_world(origin: Vector3, mirror_x: bool = false) -> AABB:
	var center := get_center()
	if mirror_x:
		center.x = -center.x
	return AABB(origin + center - get_half_extents(), bounds.size)
