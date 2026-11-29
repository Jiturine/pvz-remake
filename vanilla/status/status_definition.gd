@abstract class_name StatusDefinition extends RefCounted
## 状态的静态定义

var duration := 0.0
var intensity := 1.0
var period := 0.0
var max_stacks := 1

func initialize(data: Dictionary) -> void:
	duration = data.get("duration", duration)
	intensity = data.get("intensity", intensity)
	period = data.get("period", period)
	max_stacks = data.get("max_stacks", max_stacks)

@abstract func apply(target_comp: StatusComponent, instance: StatusInstance) -> void

@abstract func remove(target_comp: StatusComponent, instance: StatusInstance) -> void

## 重复施加后更新持续效果，不重建实例。
func on_updated(_target_comp: StatusComponent, _instance: StatusInstance) -> void:
	pass

## 每次成功施加的即时效果；读档不重放。
func on_inflicted(_target_comp: StatusComponent, _instance: StatusInstance) -> void:
	pass

func on_tick(_target_comp: StatusComponent, _instance: StatusInstance) -> void:
	pass
