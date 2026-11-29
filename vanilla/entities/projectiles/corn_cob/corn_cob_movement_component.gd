class_name CornCobMovementComponent extends MovementComponent
## 加农炮专用轨迹：炮口竖直升空，再从目标上方竖直落下。
## 轨迹以屏幕坐标定义，不参与普通抛射物的沿途碰撞和出界销毁。

## 炮弹上升时间(秒)
var ascent_time := 0.88

## 炮弹下落时间(秒)
var descent_time := 0.825

## 离开发射点和目标点的屏幕高度(像素)
var flight_height := 700.0

var launch_position := Vector2.ZERO

var target_position := Vector2.ZERO

var age := 0.0

var _launched := false

func _physics_process(delta: float) -> void:
    if not enabled or not _launched:
        return
    age = minf(age + delta, ascent_time + descent_time)
    _apply_position()
    if age >= ascent_time + descent_time:
        _launched = false
        hit_ground()

func initialize(data: Dictionary) -> void:
    super(data)
    ascent_time = data.get("ascent_time", ascent_time)
    descent_time = data.get("descent_time", descent_time)
    flight_height = data.get("flight_height", flight_height)

func enter_context(_context: Node) -> void:
    if _launched:
        _apply_position()

func save() -> Dictionary:
    return {
        "ascent_time": ascent_time,
        "descent_time": descent_time,
        "flight_height": flight_height,
        "launch_position": launch_position,
        "target_position": target_position,
        "age": age,
        "launched": _launched,
    }

func restore(data: Dictionary) -> void:
    super(data)
    ascent_time = data.get("ascent_time", ascent_time)
    descent_time = data.get("descent_time", descent_time)
    flight_height = data.get("flight_height", flight_height)
    launch_position = data.get("launch_position", Vector2.ZERO)
    target_position = data.get("target_position", Vector2.ZERO)
    age = data.get("age", 0.0)
    _launched = data.get("launched", false)

func launch(origin: Vector2, target: Vector2) -> void:
    launch_position = origin
    target_position = target
    age = 0.0
    _launched = true

# 弹体根节点负责屏幕位置，只有 Body 跟随飞行方向旋转。
func _apply_position() -> void:
    var projectile := get_parent() as CornCob
    if age < ascent_time:
        var progress := age / ascent_time
        projectile.global_position = launch_position + Vector2.UP * progress * flight_height
        # 原版旋转矩阵的正方向与 Godot 相反；上升朝上，下落朝下。
        projectile.body.rotation = -PI * 0.5
    else:
        var progress := (age - ascent_time) / descent_time
        projectile.global_position = target_position + Vector2.UP * (1.0 - progress) * flight_height
        projectile.body.rotation = PI * 0.5

## 命中只对存活敌人结算一次，巨人由炮弹实际造成的死亡计数。
func hit_ground() -> void:
    var projectile := get_parent() as CornCob
    var board := (get_parent() as Entity).context as Board
    var grid := board.coord_2d_to_grid(target_position)
    var center := board.coord_grid_to_3d(grid.x, grid.y)
    center.x += board.coord_2d_x_to_3d_x(target_position.x - board.coord_3d_to_2d(center).x)
    center.z = board.get_ground_z(center)
    var shape := SphereShape3D.new()
    shape.radius = projectile.blast_radius
    for target in board.query_characters(shape, center + Vector3(0.0, 0.0, 0.5)):
        if not target is Zombie or target.faction == projectile.faction or not GameplayQuery.is_alive(target):
            continue
        var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
        health_comp.take_damage(projectile.damage, {
            "source": projectile, "damage_type": &"explosion", "corpse_mode": &"remove",
        })
        if target is Gargantuar and health_comp.current_health <= 0:
            Global.game.get_battle_for(board).battle_achievements.record_cob_kill()
    projectile.show_impact(target_position)
