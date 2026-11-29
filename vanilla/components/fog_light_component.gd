class_name FogLightComponent extends Component
## 植物提供的驱雾能力；迷雾规则读取启用状态、范围和强度，统一更新浓度。

## 驱雾范围的横向、纵向半径，以迷雾格点为单位。
var grid_half_extents := Vector2i(1, 1)

## 格点相对植物的最大曼哈顿距离，即横纵距离绝对值之和。
## 与半径共同裁剪范围：火炬树桩为 1，路灯花为 4。
var max_grid_distance := 1

## 对迷雾规则当前清除速度的倍率；1.0 为原版强度，0.0 不清除迷雾。
var clear_strength := 1.0

func initialize(data: Dictionary) -> void:
	grid_half_extents = data.get("grid_half_extents", grid_half_extents)
	max_grid_distance = data.get("max_grid_distance", max_grid_distance)
	clear_strength = data.get("clear_strength", clear_strength)

func save() -> Dictionary:
	return {
		"grid_half_extents": grid_half_extents,
		"max_grid_distance": max_grid_distance,
		"clear_strength": clear_strength,
	}

func restore(data: Dictionary) -> void:
	initialize(data)

## 判断相对植物格子的迷雾格点是否位于驱雾范围内。
func affects_offset(offset: Vector2i) -> bool:
	var distance := offset.abs()
	return distance.x <= grid_half_extents.x and distance.y <= grid_half_extents.y \
		and distance.x + distance.y <= max_grid_distance
