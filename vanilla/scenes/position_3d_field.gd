@abstract class_name Position3DField extends Node

@abstract func coord_2d_y_to_3d_z(y: float) -> float

@abstract func coord_2d_x_to_3d_x(x: float) -> float

func is_out_of_field(_coord: Vector3) -> bool:
	return false

func coord_2d_to_3d_in_xoz(coord: Vector2) -> Vector3:
	return Vector3(
		coord_2d_x_to_3d_x(coord.x),
		0.0,
		coord_2d_y_to_3d_z(coord.y),
	)
