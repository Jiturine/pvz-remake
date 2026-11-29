class_name AlmanacPreview extends Control
## 在独立画布内保留实体各部分的绘制顺序。

@export var subject_position := Vector2(100, 100)
@export var show_background := true

@export var background: Control
@export var viewport: SubViewport
@export var subject_node: Node2D

func show_entry(entry: AlmanacEntry, anchor_position := Vector2.INF) -> bool:
	clear()
	if entry == null or not entry.is_unlocked():
		return false
	subject_node.position = subject_position if anchor_position == Vector2.INF else anchor_position
	var backdrop := entry.create_background(background) if show_background else null
	var subject := entry.create_preview(subject_node)
	if subject is Character and subject.shadow and subject.body:
		subject.shadow.z_index = mini(subject.shadow.z_index, subject.body.z_index - 1)
	return subject != null or backdrop != null

func clear() -> void:
	for layer in [background, subject_node]:
		for child in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
