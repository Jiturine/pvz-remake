class_name ButterStatusVisual extends Node2D
## 挂在僵尸身上的黄油定身效果

func _ready() -> void:
	# 抵消头部继承的缩放大小，保留镜像方向与挂点的位置、旋转。
	global_transform = global_transform.orthonormalized()
