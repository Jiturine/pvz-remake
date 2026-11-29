class_name WallnutBowlingComponent extends Component
## 坚果保龄球玩法组件，负责滚动、换行、碰撞伤害和爆炸变体。

const VARIANT_NORMAL := &"normal"
const VARIANT_EXPLOSIVE := &"explosive"

## 纵向滚动速度
const ROW_SPEED := 200.0 / 80.0

## 碰撞检测半径
const HIT_RADIUS := 34.0 / 80.0

## 爆炸半径
const EXPLOSION_RADIUS := 90.0 / 80.0

## 当前卡片选择的保龄球变体。
var bowling_variant: StringName = VARIANT_NORMAL

var _row_direction := 0

var _target_row := -1
## 每颗普通保龄球自己的命中次数，随该实体保存。
var _hit_count := 0

# 上一次检测时范围内的有效僵尸
var _touching: Dictionary[int, bool] = {}

var _query_shape: SphereShape3D

func _ready() -> void:
    _query_shape = SphereShape3D.new()
    _query_shape.radius = HIT_RADIUS

func _process(delta: float) -> void:
    var board := (get_parent() as Entity).context as Board
    if not enabled: return
    var wallnut := get_parent() as Wallnut
    var occupancy_comp := Component.get_comp(wallnut, GridOccupancyComponent) as GridOccupancyComponent
    if occupancy_comp != null and not occupancy_comp.cells.is_empty():
        occupancy_comp.set_cells([])
    var position_comp := Component.get_comp(wallnut, Position3DComponent) as Position3DComponent
    _update_ground_movement(position_comp, wallnut)
    _update_row_motion(position_comp, delta)
    _check_hits(position_comp, wallnut)
    if position_comp.position_3d.x > board.get_grid_right_boundary() + 1.0:
        wallnut.queue_free()

## 设置变体（普通/爆炸）
func configure_variant(variant: StringName) -> void:
    bowling_variant = variant
    var wallnut := get_parent() as Wallnut
    if wallnut:
        wallnut.is_idle = false
        # 变体颜色独立占用一层，切回普通坚果时不清除受伤等其他效果。
        if bowling_variant == VARIANT_EXPLOSIVE:
            wallnut.body.set_blend_multiply(&"bowling_explosive", Color(1.0, 64.0 / 255.0, 64.0 / 255.0))
        else:
            wallnut.body.remove_blend_multiply(&"bowling_explosive")

func play_planting_feedback(_planted: Plant) -> void:
    Global.audio_manager.play_sfx(&"bowling")

func save() -> Dictionary:
    return {
        "bowling_variant": bowling_variant,
        "row_direction": _row_direction,
        "hit_count": _hit_count,
        "touching": _touching.duplicate(),
        "target_row": _target_row
    }

func restore(data: Dictionary) -> void:
    bowling_variant = StringName(data.get("bowling_variant", VARIANT_NORMAL))
    _row_direction = int(data.get("row_direction", 0))
    _target_row = int(data.get("target_row", -1))
    _hit_count = data["hit_count"]
    _touching = data["touching"].duplicate()
    add_post_restore(func(_context: RestoreContext) -> void:
        configure_variant(bowling_variant)
    )

# 更新向右的滚动位移
func _update_ground_movement(position_comp: Position3DComponent, wallnut: Wallnut) -> void:
    var board := (get_parent() as Entity).context as Board
    var ground_offset_2d := wallnut.sample_ground_motion()
    position_comp.position_3d.x -= board.coord_2d_x_to_3d_x(ground_offset_2d)

# 更新碰撞后改道的纵向的位移
func _update_row_motion(position_comp: Position3DComponent, delta: float) -> void:
    var board := (get_parent() as Entity).context as Board
    if _target_row < 0:
        return
    var target_y := board.coord_grid_to_3d(0, _target_row).y
    position_comp.position_3d.y = move_toward(position_comp.position_3d.y, target_y, ROW_SPEED * delta)
    if is_equal_approx(position_comp.position_3d.y, target_y):
        var last_row := board.get_grid_rows() - 1
        if _target_row <= 0:
            _row_direction = 1
        elif _target_row >= last_row:
            _row_direction = -1
        _target_row = clampi(_target_row + _row_direction, 0, last_row)

# 检测碰撞目标，选取范围内 x 坐标最小的僵尸
func _check_hits(position_comp: Position3DComponent, wallnut: Wallnut) -> void:
    var board := (get_parent() as Entity).context as Board
    var nearest_row := board.get_nearest_row(position_comp.position_3d)
    var row_center_y := board.coord_grid_to_3d(0, nearest_row).y
    # 接近行中心才允许命中
    if absf(position_comp.position_3d.y - row_center_y) > 0.025:
        _touching.clear()
        return
    # 这一帧范围内所有有效僵尸
    var current: Dictionary[int, bool] = {}
    var target: Zombie
    var target_x := INF
    for geometry_comp in board.intersect(_query_shape, position_comp.position_3d + Vector3(0.0, 0.0, 0.35)):
        var zombie := geometry_comp.get_parent() as Zombie
        if zombie == null or zombie.faction == wallnut.faction or not GameplayQuery.is_alive(zombie):
            continue
        # 稳定标识随快照保留，读档不能把仍贴着坚果的僵尸再次算作新命中。
        var target_id := zombie.ensure_persistent_id()
        if current.has(target_id):
            continue
        current[target_id] = true
        if _touching.has(target_id):
            continue
        var zombie_position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
        var zombie_x := zombie_position_comp.position_3d.x if zombie_position_comp else geometry_comp.get_center_3d().x
        if target == null or zombie_x < target_x:
            target = zombie
            target_x = zombie_x
    _touching = current
    if target == null:
        return
    if bowling_variant == VARIANT_EXPLOSIVE:
        _explode(position_comp, wallnut)
        return
    _hit_zombie(target, wallnut)
    _choose_next_row(position_comp)

func _hit_zombie(zombie: Zombie, wallnut: Wallnut) -> void:
    var board := wallnut.context as Board
    board.camera.shake(Vector2(1.0, -2.0), 0.12)
    _hit_count += 1
    if _hit_count >= 5:
        Global.game.achievement_manager.unlock(&"vanilla:roll_some_heads")
    var health_comp := Component.get_comp(zombie, HealthComponent) as HealthComponent
    if health_comp:
        var shield_comp: FrontShieldArmorComponent = null
        var helmet_comp: ZombieArmorComponent = null
        # 只选择本次攻击能够命中的有效防具；盾牌优先于头盔，节点顺序不影响层级。
        for child in zombie.get_children():
            var armor_comp := child as ZombieArmorComponent
            if armor_comp == null or not armor_comp.can_absorb_damage({"source": wallnut, "damage_type": &"normal"}):
                continue
            if armor_comp is FrontShieldArmorComponent:
                if shield_comp == null:
                    shield_comp = armor_comp as FrontShieldArmorComponent
            elif helmet_comp == null:
                helmet_comp = armor_comp

        if shield_comp is ScreenDoorShieldComponent and _row_direction != 0:
            # 已进入换行状态的坚果撞铁门：伤害可穿过破损防具继续结算。
            health_comp.take_damage(1800, {"source": wallnut, "damage_type": &"normal"})
        elif shield_comp != null:
            # 普通盾牌（含初始直线滚动时的铁门）：只伤害当前盾牌。
            health_comp.take_damage(400, {"source": wallnut, "damage_type": &"normal", "stop_at_armor": true})
        elif helmet_comp != null:
            LawnAudio.projectile_impact(zombie, &"")
            # 无有效盾牌时伤害头盔，破坏头盔的剩余伤害不传给本体。
            health_comp.take_damage(900, {"source": wallnut, "damage_type": &"normal", "stop_at_armor": true})
        else:
            health_comp.take_damage(1800, {"source": wallnut, "damage_type": &"normal"})
    
    Global.audio_manager.play_sfx(&"bowlingimpact")

func _choose_next_row(position_comp: Position3DComponent) -> void:
    var board := (get_parent() as Entity).context as Board
    var row := board.get_nearest_row(position_comp.position_3d)
    var last_row := board.get_grid_rows() - 1
    if row <= 0:
        _row_direction = 1
    elif row >= last_row:
        _row_direction = -1
    elif _row_direction == 0:
        _row_direction = -1 if randf() < 0.5 else 1
    else:
        _row_direction *= -1
    _target_row = clampi(row + _row_direction, 0, last_row)

func _explode(position_comp: Position3DComponent, wallnut: Wallnut) -> void:
    var board := (get_parent() as Entity).context as Board
    var shape := SphereShape3D.new()
    shape.radius = EXPLOSION_RADIUS
    var hit: Dictionary[int, bool] = {}
    for geometry_comp in board.intersect(shape, position_comp.position_3d):
        var zombie := geometry_comp.get_parent() as Zombie
        if zombie == null or zombie.faction == wallnut.faction \
                or not GameplayQuery.is_alive(zombie) or hit.has(zombie.get_instance_id()):
            continue
        hit[zombie.get_instance_id()] = true
        var health_comp := Component.get_comp(zombie, HealthComponent) as HealthComponent
        if health_comp:
            health_comp.take_damage(1800, {"source": wallnut, "damage_type": &"ash"})
    var powie := Global.entity_registry.create(&"powie") as Powie
    if powie:
        board.add_effect(powie, wallnut.global_position)
    Global.audio_manager.play_sfx(&"cherrybomb")
    Global.audio_manager.play_sfx(&"bowlingimpact2")
    board.camera.shake(Vector2(3.0, -4.0), 0.12)
    wallnut.queue_free()
