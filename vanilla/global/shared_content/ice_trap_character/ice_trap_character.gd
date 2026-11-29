extends Node2D
## 冰冻贴冰以角色所在位置的地面为基准，不跟随身体下沉或离地。

func _ready() -> void:
	_update_ground_position()

func _process(_delta: float) -> void:
	_update_ground_position()

func _update_ground_position() -> void:
	var character := get_parent() as Character
	if character == null or not character.context is Board:
		return
	var board := character.context as Board
	var point := (Component.require_comp(character, Position3DComponent) as Position3DComponent).position_3d
	point.z = board.get_ground_z(point)
	global_position = board.coord_3d_to_2d(point)
