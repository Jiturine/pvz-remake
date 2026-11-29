class_name ScaredyShroomComponent extends Component
## 胆小菇用于检测附近敌人并缩头的组件

## 缩头半径
var fear_radius := 120.0 / 80.0

var _fear_shape: SphereShape3D

var _fear_gizmo_id: int = -1

func _ready() -> void:
    _fear_shape = SphereShape3D.new()
    _fear_shape.radius = fear_radius
    var scaredy := get_parent() as ScaredyShroom
    scaredy.scared_animation_end.connect(_on_scared_animation_end)
    scaredy.grow_animation_end.connect(_on_grow_animation_end)

func _process(_delta: float) -> void:
    if not enabled:
        return
    var scaredy := get_parent() as ScaredyShroom
    if scaredy.is_sleeping:
        return
    var attack_comp := Component.require_comp(scaredy, ScaredyShroomAttackComponent) as ScaredyShroomAttackComponent
    if scaredy.animation_state in [ScaredyShroom.AnimationState.Scared,
        ScaredyShroom.AnimationState.ScaredIdle, ScaredyShroom.AnimationState.Grow]:
        # 非 READY 状态每帧把 LaunchCounter 重置为 150 tick。
        attack_comp.restart_full_cooldown()
    match scaredy.animation_state:
        ScaredyShroom.AnimationState.Idle:
            # 原版射击期间不会中途缩头。
            if not attack_comp.has_pending_animation_shot() and not scaredy.is_shooting() and _has_nearby_enemy():
                scaredy.animation_state = ScaredyShroom.AnimationState.Scared
                attack_comp.restart_full_cooldown()
        ScaredyShroom.AnimationState.ScaredIdle:
            if not _has_nearby_enemy():
                scaredy.animation_state = ScaredyShroom.AnimationState.Grow
                
func initialize(data: Dictionary) -> void:
    fear_radius = data.get("fear_radius", fear_radius)
    
func save() -> Dictionary:
    return {
        "fear_radius": fear_radius
    }
    
func restore(data: Dictionary):
    fear_radius = data.get("fear_radius", fear_radius)

func enter_context(_context: Node) -> void:
    if _fear_gizmo_id != -1:
        return
    _fear_gizmo_id = Global.gizmo_manager.add_sphere(
        get_parent(),
        _get_fear_gizmo_center,
        func() -> float: return fear_radius,
        Color.ORANGE,
        &"custom",
    )

func exit_context() -> void:
    if _fear_gizmo_id == -1:
        return
    Global.gizmo_manager.remove(_fear_gizmo_id)
    _fear_gizmo_id = -1

func _get_fear_gizmo_center() -> Vector3:
    var scaredy := get_parent() as ScaredyShroom
    var position_comp := Component.require_comp(scaredy, Position3DComponent) as Position3DComponent
    return position_comp.position_3d + Vector3(0.0, 0.0, 20.0 / 80.0)

func _has_nearby_enemy() -> bool:
    var board := (get_parent() as Entity).context as Board
    var scaredy := get_parent() as ScaredyShroom
    var position_comp := Component.require_comp(scaredy, Position3DComponent) as Position3DComponent
    var origin := position_comp.position_3d + Vector3(0, 0, 20.0 / 80.0)
    for geometry_comp in board.intersect(_fear_shape, origin):
        if geometry_comp and geometry_comp.get_parent() is Zombie:
            var zombie := geometry_comp.get_parent() as Zombie
            if zombie.faction != scaredy.faction and not GameplayQuery.is_dying(zombie) and GameplayQuery.is_alive(zombie):
                return true
    return false

func _on_scared_animation_end() -> void:
    var scaredy := get_parent() as ScaredyShroom
    if scaredy.animation_state == ScaredyShroom.AnimationState.Scared:
        scaredy.animation_state = ScaredyShroom.AnimationState.ScaredIdle


func _on_grow_animation_end() -> void:
    var scaredy := get_parent() as ScaredyShroom
    if scaredy.animation_state == ScaredyShroom.AnimationState.Grow:
        scaredy.animation_state = ScaredyShroom.AnimationState.Idle
