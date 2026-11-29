class_name PlantingPlan extends RefCounted
## 一次能否种植查询的结果

var coord: Vector2i
var cells: Array[Dictionary] = []
var position_3d: Vector3
var position_target: Plant
var replacements: Array[Plant] = []
var requires_support := true
var failure: StringName
var failure_coord: Vector2i
