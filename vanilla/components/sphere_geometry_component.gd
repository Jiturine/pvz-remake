class_name SphereGeometryComponent extends GeometryComponent

var radius: float = 0.0

func initialize(data: Dictionary) -> void:
	super.initialize(data)
	radius = data.get("radius", radius)
	_create_shape()

func save() -> Dictionary:
	var data := super.save()
	data["radius"] = radius
	return data

func restore(data: Dictionary):
	super.restore(data)
	radius = data["radius"]
	_create_shape()
	
func _create_shape():
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = radius
	shape = sphere_shape

func enter_context(context_node: Node) -> void:
	var board := context_node as Board
	super.enter_context(board)
	if _gizmo_id != -1:
		return
	var entity := get_parent()
	if not entity:
		return
	_gizmo_id = Global.gizmo_manager.add_sphere(
		entity,
		_get_gizmo_center,
		func(): return radius,
		Color.YELLOW,
		&"geometry",
	)
