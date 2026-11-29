class_name WinterMelonAttackComponent extends LobbedPlantAttackComponent
## 冰西瓜投手的攻击组件。

var _gizmo_id := -1

func initialize(data: Dictionary) -> void:
    attack_cd_range = Vector2(2.86, 3.0)
    minimum_lob_distance = 40.0 / 80.0
    projectile_id = &"frozen_melon"
    attack_damage = 80
    super.initialize(data)

func enter_context(_context: Node) -> void:
    if _gizmo_id != -1:
        return
    _gizmo_id = Global.gizmo_manager.add_box(self, _gizmo_center, _gizmo_half_extents,
        Color(0.3, 0.75, 1.0), &"attack")


func exit_context() -> void:
    if _gizmo_id != -1:
        Global.gizmo_manager.remove(_gizmo_id)
        _gizmo_id = -1


func _gizmo_center() -> Vector3:
    var board := (get_parent() as Entity).context as Board
    var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
    var right := board.get_projectile_right_boundary()
    return position_comp.position_3d + Vector3(maxf(right - position_comp.position_3d.x, 0.0) * 0.5, 0.0, 0.375)


func _gizmo_half_extents() -> Vector3:
    var board := (get_parent() as Entity).context as Board
    var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
    return Vector3(maxf(board.get_projectile_right_boundary() - position_comp.position_3d.x, 0.0) * 0.5,
        0.5, 0.375)

func _shoot(target: Character) -> void:
    super._shoot(target)
    Global.audio_manager.play_sfx(&"snow_pea_sparkles")
