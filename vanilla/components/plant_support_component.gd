class_name PlantSupportComponent extends Component
## 提供同格其它植物的承载面，可用于底座或自带支撑的植物。

var height := 0.0

func get_surface_height() -> float:
	var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	return position_comp.position_3d.z + height

func save() -> Dictionary:
	return {"height": height}

func restore(data: Dictionary) -> void:
	height = data["height"]
