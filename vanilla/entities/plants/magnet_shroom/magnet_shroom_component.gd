class_name MagnetShroomComponent extends Component
## 磁力菇吸取敌方铁器功能的组件

## 吸走一件铁器后，恢复吸取能力所需的时间(秒)。
var recharge_duration := 15.0

## 目标未啃咬时的球形吸取范围半径(3D 格单位)。
var normal_radius := 270.0 / 80.0

## 目标正在啃咬时的球形吸取范围半径(3D 格单位)。
var eating_radius := 320.0 / 80.0

const ARRIVAL_DISTANCE := 0.5

# 吸取快照与存档共用的铁器外观；Sprite 位于普通 Node 组件下，变换与身体独立。
const ITEM_APPEARANCE_PROPERTIES := [
    &"texture", &"centered", &"offset", &"hframes", &"vframes", &"frame", &"flip_h", &"flip_v",
]

var recharge_remaining := 0.0

var item_sprite: Sprite2D

var _normal_gizmo_id := -1
var _eating_gizmo_id := -1

func _ready() -> void:
    _ensure_item_sprite()

func _process(delta: float) -> void:
    if not enabled:
        return
    _update_item_motion(delta)
    var plant := get_parent() as MagnetShroom
    # 睡眠只暂停索敌和充能；已经吸出的铁器继续飞向磁力菇。
    if plant.is_sleeping:
        return
    if recharge_remaining > 0.0:
        recharge_remaining = maxf(recharge_remaining - delta, 0.0)
        if recharge_remaining == 0.0:
            item_sprite.hide()
            plant.become_ready()
        return
    var target := _find_target()
    if target:
        _extract(target)

func initialize(data: Dictionary) -> void:
    recharge_duration = data.get("recharge_duration", recharge_duration)
    normal_radius = data.get("normal_radius", normal_radius)
    eating_radius = data.get("eating_radius", eating_radius)

## 普通范围为黄色，啃咬目标的范围为橙色；与实际物理查询使用同一球心、半径。
func enter_context(_context: Node) -> void:
    if _normal_gizmo_id != -1:
        return
    _normal_gizmo_id = Global.gizmo_manager.add_sphere(
        self, _get_center, func() -> float: return normal_radius, Color.YELLOW, &"attack",
    )
    _eating_gizmo_id = Global.gizmo_manager.add_sphere(
        self, _get_center, func() -> float: return eating_radius, Color.ORANGE, &"attack",
    )

func exit_context() -> void:
    Global.gizmo_manager.remove(_normal_gizmo_id)
    Global.gizmo_manager.remove(_eating_gizmo_id)
    _normal_gizmo_id = -1
    _eating_gizmo_id = -1

func save() -> Dictionary:
    var item := {"visible": item_sprite.visible}
    if item_sprite.visible:
        item["transform"] = item_sprite.transform
        item["z_index"] = item_sprite.z_index
        for property: StringName in ITEM_APPEARANCE_PROPERTIES:
            item[property] = item_sprite.get(property)
    return {
        "recharge_duration": recharge_duration,
        "normal_radius": normal_radius,
        "eating_radius": eating_radius,
        "recharge_remaining": recharge_remaining,
        "item": item,
    }

func restore(data: Dictionary) -> void:
    initialize(data)
    _ensure_item_sprite()
    recharge_remaining = data.get("recharge_remaining", 0.0)
    var item: Dictionary = data.get("item", {})
    item_sprite.visible = item.get("visible", false)
    if item_sprite.visible:
        _apply_item_appearance(item)
        item_sprite.transform = item["transform"]
        item_sprite.z_index = item["z_index"]

func _find_target() -> MagnetizableComponent:
    var plant := get_parent() as MagnetShroom
    var plant_position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
    var board := (get_parent() as Entity).context as Board
    var origin := plant_position_comp.position_3d
    var closest_comp: MagnetizableComponent
    var closest_score := INF
    var shape := SphereShape3D.new()
    # 分别查询两种啃咬状态对应的球体，范围是否相交完全交给 Geometry 判断。
    for biting: bool in [false, true]:
        shape.radius = eating_radius if biting else normal_radius
        for geometry_comp in board.intersect(shape, origin):
            var zombie := geometry_comp.get_parent() as Zombie
            if zombie == null or zombie.faction == plant.faction or GameplayQuery.is_dying(zombie) or not GameplayQuery.is_alive(zombie):
                continue
            if zombie.has_tag(&"off_ground") or zombie.has_tag(&"entering_pool") or zombie.has_tag(&"headless"):
                continue
            var attack_comp := Component.get_comp(zombie, ZombieBiteAttackComponent) as ZombieBiteAttackComponent
            if (attack_comp != null and attack_comp.is_biting()) != biting:
                continue
            var equipment_comp := Component.get_comp(zombie, MagnetizableComponent) as MagnetizableComponent
            if equipment_comp == null or not equipment_comp.can_be_magnetized():
                continue
            var target_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
            if target_position_comp.position_3d.x > board.get_grid_right_boundary():
                continue
            var row_difference := absi(roundi(target_position_comp.position_3d.y - origin.y))
            if row_difference > 2:
                continue
            # 范围内优先吸取距离近、跨行少的铁器；距离统一使用 3D 格单位。
            var score := origin.distance_to(geometry_comp.get_center_3d()) + row_difference
            if score < closest_score:
                closest_comp = equipment_comp
                closest_score = score
    return closest_comp

func _extract(equipment_comp: MagnetizableComponent) -> void:
    var snapshot := equipment_comp.extract_for_magnet()
    _apply_item_appearance(snapshot)
    item_sprite.global_transform = snapshot["global_transform"]
    item_sprite.z_index = MagnetizableComponent.get_sprite_z_index((get_parent() as MagnetShroom).body) + 1
    # 源贴图可能以左上角为原点；改为中心原点，同时补偿位置以免吸取瞬间跳动。
    var visual_center := item_sprite.to_global(item_sprite.get_rect().get_center())
    item_sprite.centered = true
    item_sprite.offset = Vector2.ZERO
    item_sprite.global_position = visual_center
    item_sprite.show()
    recharge_remaining = recharge_duration
    (get_parent() as MagnetShroom).play_shooting()

func _apply_item_appearance(data: Dictionary) -> void:
    for property: StringName in ITEM_APPEARANCE_PROPERTIES:
        item_sprite.set(property, data[property])

func _update_item_motion(delta: float) -> void:
    if item_sprite == null or not item_sprite.visible: return
    var plant := get_parent() as MagnetShroom
    var destination := plant.item_marker.global_position
    var difference := destination - item_sprite.global_position
    # 只跟随挂点位置，不继承身体动画的旋转、缩放
    if difference.length() <= ARRIVAL_DISTANCE:
        item_sprite.global_position = destination
        return
    item_sprite.global_position += difference * (1.0 - pow(0.95, delta / 0.01))

func _ensure_item_sprite() -> void:
    if item_sprite: return
    item_sprite = Sprite2D.new()
    item_sprite.name = "MagnetItem"
    # 铁器保持独立变换，吸取时统一放在磁力菇身体上方。
    item_sprite.z_as_relative = false
    item_sprite.hide()
    add_child(item_sprite)

func _get_center() -> Vector3:
    return (Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent).position_3d
