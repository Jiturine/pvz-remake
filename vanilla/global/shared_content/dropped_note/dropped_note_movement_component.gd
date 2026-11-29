class_name DroppedNoteMovementComponent extends Component
## 管理僵尸纸条从最后一只僵尸处抛出并落地的运动。

const GRAVITY := 900.0

## 当前屏幕速度。
var velocity := Vector2.ZERO
## 落地时的全局 Y 坐标。
var ground_y := 0.0
var _touch_ground := false


## 按原版关卡奖励的抛物线方式生成纸条。
func create_from_drop(origin: Vector2) -> void:
	var note := get_parent() as DroppedNote
	note.global_position = origin
	velocity = Vector2(randf_range(-50.0, 50.0), randf_range(-500.0, -300.0))
	# 原版纸条等大型奖励的落点会比普通钱币再向上偏移 30px。
	ground_y = clampf(origin.y + randf_range(15.0, 35.0), 50.0, 491.0)


func _process(delta: float) -> void:
	var note := get_parent() as DroppedNote
	if note.is_picked_up or _touch_ground:
		return
	velocity.y += GRAVITY * delta
	note.global_position += velocity * delta
	if note.global_position.y >= ground_y:
		note.global_position.y = ground_y
		_touch_ground = true


func save() -> Dictionary:
	return {"velocity": velocity, "ground_y": ground_y, "touch_ground": _touch_ground}


func restore(data: Dictionary) -> void:
	velocity = data.get("velocity", Vector2.ZERO)
	ground_y = float(data.get("ground_y", 0.0))
	_touch_ground = bool(data.get("touch_ground", false))
