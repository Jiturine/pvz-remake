class_name Sun extends Entity
## 可以点击收集的阳光实体

## 当被收集时触发
signal collected

## 未被收集的阳光自然过期时发出。
signal expired

@export var button: Button

## 阳光价值
var sun_value: int

## 是否已被点击收集
var is_collected: bool = false

func _ready():
	var new_scale := sun_value / 25.0
	self.scale = Vector2(new_scale, new_scale)

func save() -> Dictionary:
	var data := super.save()
	data["sun_value"] = sun_value
	data["is_collected"] = is_collected
	return data

func restore(data: Dictionary):
	super.restore(data)
	sun_value = data["sun_value"]
	is_collected = data["is_collected"]
	if is_collected:
		button.queue_free()

## 自然淡出结束
func expire() -> void:
	if is_collected or is_queued_for_deletion():
		return
	queue_free()
	expired.emit()

func _on_button_pressed():
	if is_collected or is_queued_for_deletion():
		return
	is_collected = true
	button.queue_free()
	collected.emit()
