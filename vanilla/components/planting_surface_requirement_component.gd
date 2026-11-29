class_name PlantingSurfaceRequirementComponent extends PlantingRequirementComponent
## 候选植物对落地表面的要求。

enum Surface {
	Land,
	Water,
	OpenWater,
	SolidGround,
}

@export var surface: Surface

func _init(required_surface: Surface = Surface.Land) -> void:
	surface = required_surface

func save() -> Dictionary:
	return {"surface": surface}

func restore(data: Dictionary) -> void:
	surface = data["surface"]

func evaluate(board: Board, plan: PlantingPlan) -> StringName:
	if surface == Surface.OpenWater:
		plan.requires_support = false
	for cell in plan.cells:
		var coord: Vector2i = cell.coord
		var water := board.is_water_row(coord.y)
		match surface:
			Surface.Land:
				if water:
					return &"requires_land"
			Surface.Water:
				if not water:
					return &"requires_water"
			Surface.OpenWater:
				if not water or board.has_plant(coord, &"bottom"):
					return &"requires_open_water"
			Surface.SolidGround:
				if water or not board.has_solid_ground(coord):
					return &"requires_solid_ground"
	return &""
