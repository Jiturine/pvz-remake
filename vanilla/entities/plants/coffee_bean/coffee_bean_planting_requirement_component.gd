class_name CoffeeBeanPlantingRequirementComponent extends PlantingRequirementComponent
## 咖啡豆的落点与唤醒组件共用休眠目标查询。

func evaluate(board: Board, plan: PlantingPlan) -> StringName:
	var target := CoffeeBeanComponent.find_sleeping_plant(board, plan.coord)
	if target == null:
		return &"missing_sleeping_target"
	plan.position_target = target
	plan.requires_support = false
	return &""
