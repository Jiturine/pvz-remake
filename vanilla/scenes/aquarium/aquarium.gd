class_name Aquarium extends ZenGardenScene
## 水族馆

func configure_plant_visual(plant: Plant, _preview := false) -> void:
	if plant.has_method(&"show_aquarium_idle"):
		plant.call(&"show_aquarium_idle")
