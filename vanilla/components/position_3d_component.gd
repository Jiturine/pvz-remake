class_name Position3DComponent extends Component
## 在战场的单位具有的支持3D坐标的组件

## 为每条逻辑行预留一小段局部绘制层级
const DEPTH_LAYER_STRIDE := 100

var position_3d: Vector3

## 是否把逻辑位置投影到实体根节点。整板动画等固定二维表现可以关闭同步，
## 同时保留三维位置供碰撞和战斗查询使用。
var sync_visual_position := true

## 是否随逻辑行更新根节点绘制层级，由装配设置。
var sync_depth_sort := false

## 需要贴地投影的阴影；层级由装配设置。
var shadow: Node2D

## 影子所落承载面的世界高度
var shadow_surface_z: float = 0.0

## 玩法显式指定的贴地视觉偏移，不受场景节点位置影响。
var shadow_offset_2d := Vector2.ZERO

func _process(_delta: float):
	if enabled:
		calc_position_2d()

func save() -> Dictionary:
	return {
		"sync_visual_position": sync_visual_position,
		"sync_depth_sort": sync_depth_sort,
		"shadow_path": get_parent().get_path_to(shadow) if shadow != null else NodePath(),
		"position_3d": position_3d,
		"shadow_surface_z": shadow_surface_z,
		"shadow_offset_2d": shadow_offset_2d,
	}

func restore(data: Dictionary):
	sync_visual_position = data.get("sync_visual_position", true)
	sync_depth_sort = data.get("sync_depth_sort", false)
	var shadow_path: NodePath = data.get("shadow_path", NodePath())
	shadow = get_parent().get_node(shadow_path) as Node2D if not shadow_path.is_empty() else null
	position_3d = data["position_3d"]
	shadow_surface_z = data.get("shadow_surface_z", 0.0)
	shadow_offset_2d = data.get("shadow_offset_2d", Vector2.ZERO)
	add_post_restore(func(_context: RestoreContext) -> void:
		# 所有实体恢复完成后重新同步投影。
		calc_position_2d()
	)

func enter_context(_context: Node) -> void:
	calc_position_2d()

func calc_position_2d():
	if not sync_visual_position:
		return
	var board := (get_parent() as Entity).context as Board
	if board:
		var parent_node := get_parent() as Node2D
		parent_node.global_position = board.coord_3d_to_2d(position_3d)
		if sync_depth_sort:
			parent_node.z_index = calculate_render_z_index(position_3d)
		if shadow:
			var shadow_position := Vector3(position_3d.x, position_3d.y, shadow_surface_z)
			shadow.global_position = board.coord_3d_to_2d(shadow_position) + shadow_offset_2d


## 保留水平坐标，把实体和影子贴回当前位置的连续场地表面。
func snap_to_ground() -> void:
	var board := (get_parent() as Entity).context as Board
	var ground_z := board.get_ground_z(position_3d)
	position_3d.z = ground_z
	shadow_surface_z = ground_z

## 计算实体在场地中的绘制层级
static func calculate_render_z_index(world_position: Vector3) -> int:
	return floori(world_position.y) * DEPTH_LAYER_STRIDE

func is_out_of_field() -> bool:
	var board := (get_parent() as Entity).context as Board
	return board.is_out_of_field(position_3d)
