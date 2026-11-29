class_name DroppedItemMovementComponent extends Component
## 掉落物的抛物线与落地运动。

var gravity := 900.0

## 普通掉落的落点偏移范围。
var ground_offset := Vector2(45.0, 65.0)
## 普通掉落的落点纵向边界。
var ground_bounds := Vector2(80.0, 521.0)
var velocity := Vector2.ZERO
var ground_y := 0.0
var touch_ground := false


func _process(delta: float) -> void:
	if touch_ground:
		return
	var item := get_parent() as Node2D
	velocity.y += gravity * delta
	item.global_position += velocity * delta
	if item.global_position.y >= ground_y:
		item.global_position.y = ground_y
		touch_ground = true


func save() -> Dictionary:
	return {
		"gravity": gravity,
		"ground_offset": ground_offset,
		"ground_bounds": ground_bounds,
		"velocity": velocity,
		"ground_y": ground_y,
		"touch_ground": touch_ground,
	}


func restore(data: Dictionary) -> void:
	gravity = data["gravity"]
	ground_offset = data["ground_offset"]
	ground_bounds = data["ground_bounds"]
	velocity = data["velocity"]
	ground_y = data["ground_y"]
	touch_ground = data["touch_ground"]


## 从指定位置高抛掉落物。
func create_from_drop(origin: Vector2) -> void:
	var item = get_parent()
	touch_ground = false
	item.global_position = origin
	velocity = Vector2(randf_range(-50.0, 50.0), randf_range(-500.0, -300.0))
	ground_y = clampf(origin.y + randf_range(ground_offset.x, ground_offset.y), ground_bounds.x, ground_bounds.y)
