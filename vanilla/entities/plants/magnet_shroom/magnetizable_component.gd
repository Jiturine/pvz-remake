@abstract class_name MagnetizableComponent extends Component
## 提供可吸取铁器的能力组件

## 查询当前是否允许取走铁器
@abstract func can_be_magnetized() -> bool

## 实际取走铁器并返回外观快照；调用前应先确认 can_be_magnetized()
@abstract func extract_for_magnet() -> Dictionary

## 换父节点后仍保留铁器的实际绘制层级，包含祖先的相对 Z 层级。
static func get_sprite_z_index(source: CanvasItem) -> int:
	var result := source.z_index
	var current := source
	while current.z_as_relative:
		current = current.get_parent() as CanvasItem
		if current == null:
			break
		result += current.z_index
	return result
