@abstract class_name GeometryComponent extends Component
## 3D 几何碰撞体基类，依赖 Position3DComponent 提供 3D 坐标。

## 静态映射：area_rid → GeometryComponent，用于碰撞结果反查
static var _rid_to_component: Dictionary = {}

## 几何体中心相对于 owner 3D 位置的偏移
var offset_3d := Vector3.ZERO

## 是否将 offset_3d 视为随实体朝向镜像的局部偏移。
var mirror_with_facing: bool = true

## Shape3D 资源 — 由子类在 initialize 或 restore 中创建
var shape: Shape3D

## PhysicsServer3D area RID，注册后有效
var area_rid: RID

func _physics_process(_delta: float) -> void:
	if enabled and area_rid.is_valid():
		_update_area_transform()

func initialize(data: Dictionary) -> void:
	offset_3d = data.get("offset_3d", offset_3d)
	mirror_with_facing = data.get("mirror_with_facing", mirror_with_facing)

func save() -> Dictionary:
	return {
		"offset_3d": offset_3d,
		"mirror_with_facing": mirror_with_facing,
	}

func restore(data: Dictionary):
	offset_3d = data["offset_3d"]
	mirror_with_facing = data.get("mirror_with_facing", mirror_with_facing)
	# enter_context() 已注册 RID；用最终 Position/Facing 再同步一次。
	add_post_restore(func(_context: RestoreContext) -> void: _update_area_transform())

## 获取几何体中心的 3D 世界坐标
func get_center_3d() -> Vector3:
	var pos_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
	
	var actual_offset := offset_3d
	if mirror_with_facing:
		var character := get_parent() as Character
		if character:
			actual_offset = character.transform_local_offset(actual_offset)
	return pos_comp.position_3d + actual_offset

#region PhysicsServer3D 注册 / 注销

func _get_space_rid() -> RID:
	var board := (get_parent() as Entity).context as Board
	return board.space_rid if board != null else RID()

# 在 PhysicsServer3D 空间中创建 Area，添加子类的 Shape3D
func _register_in_space() -> void:
	var space := _get_space_rid()
	if not space.is_valid():
		return
	if area_rid.is_valid():
		return  # 已注册
	if not shape:
		return

	area_rid = PhysicsServer3D.area_create()
	PhysicsServer3D.area_add_shape(area_rid, shape.get_rid())
	PhysicsServer3D.area_set_space(area_rid, space)
	PhysicsServer3D.area_set_monitorable(area_rid, true)
	PhysicsServer3D.area_set_collision_layer(area_rid, 1)
	PhysicsServer3D.area_set_collision_mask(area_rid, 1)
	_rid_to_component[area_rid] = self
	_update_area_transform()

# 从 PhysicsServer3D 空间注销并释放 RID
func _unregister_from_space() -> void:
	if area_rid.is_valid():
		_rid_to_component.erase(area_rid)
		PhysicsServer3D.free_rid(area_rid)
		area_rid = RID()

# 同步 area 的 Transform3D 到当前 3D 世界坐标
func _update_area_transform() -> void:
	if not area_rid.is_valid():
		return
	var xform := Transform3D(Basis(), get_center_3d())
	PhysicsServer3D.area_set_transform(area_rid, xform)

func _on_enabled() -> void:
	_register_in_space()

func _on_disabled() -> void:
	_unregister_from_space()

#endregion

var _gizmo_id: int = -1

func enter_context(_context: Node) -> void:
	if enabled:
		_register_in_space()

func exit_context() -> void:
	_unregister_from_space()
	if _gizmo_id != -1:
		Global.gizmo_manager.remove(_gizmo_id)
		_gizmo_id = -1

# 返回 gizmo 在 3D 世界空间中的中心坐标
func _get_gizmo_center() -> Vector3:
	return get_center_3d()

# 返回 gizmo 颜色（子类可重写）
func _get_gizmo_color() -> Color:
	return Color.GREEN
