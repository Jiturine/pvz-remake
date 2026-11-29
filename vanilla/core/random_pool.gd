class_name RandomPool extends RefCounted
## 加权随机池。抽取耗时 O(n)，适用于候选项较少或权重经常变化的场景。

## 非 null 数据对应权重；零和负权重不参与抽取。
var weights: Dictionary = {}

func _init(initial_weights: Dictionary = {}) -> void:
	weights = initial_weights.duplicate()

## 按权重抽取数据；没有正权重项时返回 null。抽取不会修改池。
func pick(rng: RandomNumberGenerator = null) -> Variant:
	var total := 0.0
	for weight in weights.values():
		total += maxf(float(weight), 0.0)
	if total <= 0.0:
		return null

	var roll := (rng.randf() if rng != null else randf()) * total
	var selected: Variant
	for data in weights:
		var weight := maxf(float(weights[data]), 0.0)
		if weight <= 0.0:
			continue
		selected = data
		roll -= weight
		if roll < 0.0:
			return data
	# 随机数端点或浮点误差落在总权重边界时，返回最后一个有效项。
	return selected

## 按权重抽取并移除数据；没有正权重项时返回 null
func take(rng: RandomNumberGenerator = null) -> Variant:
	var selected: Variant = pick(rng)
	if selected != null:
		weights.erase(selected)
	return selected
