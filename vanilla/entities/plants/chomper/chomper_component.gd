class_name ChomperComponent extends Component

const BITING_EXTRA_RANGE := 60.0 / 80.0

const SKIPPED_TARGET_TAGS: Array[StringName] = [
    &"immune_to_chomp", &"bungee",
]

var base_query_box := BoxRange3D.from_center_half_extents(
    Vector3(60.0 / 80.0, 0.0, 0.5), Vector3(20.0 / 80.0, 0.15, 0.5),
)
var digger_query_box := BoxRange3D.from_center_half_extents(
    Vector3(110.0 / 80.0, 0.0, 0.5), Vector3(10.0 / 80.0, 0.4, 0.5),
)

## 消化时间
var digest_duration := 40.0

## 对于不能吞咽的目标造成的单次啃咬伤害
var bite_damage := 40

var state_time_left := 0.0

var _bite_got_one := false

var _query_shape := BoxShape3D.new()
var _gizmo_id := -1

func _ready() -> void:
    var chomper := get_parent() as Chomper
    if not chomper.animation_bite.is_connected(_on_animation_bite):
        chomper.animation_bite.connect(_on_animation_bite)
    if not chomper.animation_bite_end.is_connected(_on_animation_bite_end):
        chomper.animation_bite_end.connect(_on_animation_bite_end)
    if not chomper.animation_swallow_end.is_connected(_on_animation_swallow_end):
        chomper.animation_swallow_end.connect(_on_animation_swallow_end)

func _process(delta: float) -> void:
    var chomper := get_parent() as Chomper
    if not enabled or not chomper.placed:
        return

    if chomper.is_idle:
        if not _find_trigger_targets().is_empty():
            _begin_bite(chomper)
    elif chomper.is_chewing:
        state_time_left = maxf(state_time_left - delta, 0.0)
        if state_time_left <= 0.0:
            chomper.start_swallow()

func initialize(data: Dictionary) -> void:
    digest_duration = data.get("digest_duration", digest_duration)
    bite_damage = data.get("bite_damage", bite_damage)

func save() -> Dictionary:
    return {
        "digest_duration": digest_duration,
        "bite_damage": bite_damage,
        "state_time_left": state_time_left,
        "bite_got_one": _bite_got_one,
    }

func restore(data: Dictionary) -> void:
    digest_duration = data.get("digest_duration", digest_duration)
    bite_damage = data.get("bite_damage", bite_damage)
    state_time_left = data.get("state_time_left", 0.0)
    _bite_got_one = data.get("bite_got_one", false)
    
func enter_context(_context: Node) -> void:
    if _gizmo_id != -1:
        return
    _gizmo_id = Global.gizmo_manager.add_box(
        self,
        _get_gizmo_center,
        _get_gizmo_half_extents,
        Color(0.85, 0.15, 0.85),
        &"attack",
    )

func exit_context() -> void:
    if _gizmo_id != -1:
        Global.gizmo_manager.remove(_gizmo_id)
        _gizmo_id = -1

func _begin_bite(chomper: Chomper) -> void:
    _bite_got_one = false
    chomper.start_bite()

func _on_animation_bite() -> void:
    if not enabled or not (get_parent() as Chomper).is_biting:
        return
    Global.audio_manager.play_sfx(&"bigchomp")
    _bite_got_one = _resolve_bite()

func _on_animation_bite_end() -> void:
    var chomper := get_parent() as Chomper
    if not chomper.is_biting:
        return
    if _bite_got_one:
        state_time_left = digest_duration
        chomper.start_chew()
    else:
        chomper.start_idle()

func _on_animation_swallow_end() -> void:
    var chomper := get_parent() as Chomper
    chomper.animation_state = Chomper.AnimationState.Idle

## 只在合嘴事件结算攻击，返回是否成功吞食。
func _resolve_bite() -> bool:
    var targets := _find_targets(true)
    if targets.is_empty():
        return false

    var target := targets[0]
    var health_comp := Component.get_comp(target, HealthComponent) as HealthComponent
    if not health_comp:
        return false

    if target.has_tag(&"unchompable"):
        Global.audio_manager.play_sfx(&"splat")
        health_comp.take_damage(bite_damage, {
            "source": get_parent(),
        })
        return false

    health_comp.kill({"source": get_parent(), "corpse_mode": &"remove"})
    return true

func _find_trigger_targets() -> Array[Entity]:
    var targets := _find_targets(false)
    if not targets.is_empty():
        return targets
    # 允许正在啃食的目标从额外 60px 范围触发攻击。
    for entity in _find_targets(true):
        var attack_comp := Component.get_comp(entity, ZombieBiteAttackComponent) as ZombieBiteAttackComponent
        if (attack_comp != null and attack_comp.is_biting()):
            targets.append(entity)
    return targets

func _find_targets(expand_for_biting: bool) -> Array[Entity]:
    var normal_box := base_query_box
    var digger_box := digger_query_box
    if expand_for_biting:
        normal_box = normal_box.extended_x_positive(BITING_EXTRA_RANGE)
        digger_box = digger_box.extended_x_positive(BITING_EXTRA_RANGE)

    var result := _query_targets(normal_box)
    var digger_targets := _query_targets(digger_box)
    result = result.filter(func(entity: Entity) -> bool:
        return not entity.has_tag(&"digger_walking") or digger_targets.has(entity)
    )
    return _sort_targets_by_distance(result)

func _query_targets(box: BoxRange3D) -> Array[Entity]:
    var board := (get_parent() as Entity).context as Board
    var result: Array[Entity] = []
    var position_comp := Component.get_comp(get_parent(), Position3DComponent) as Position3DComponent
    if not position_comp or not board:
        return result
    _query_shape.size = box.bounds.size
    var center := box.to_world(position_comp.position_3d, (get_parent() as Character).get_mirror_sign() < 0.0).get_center()
    for geometry_comp in board.intersect(_query_shape, center):
        var entity := geometry_comp.get_parent() as Entity
        if entity and not result.has(entity) and _can_target(entity):
            result.append(entity)
    return result

func _sort_targets_by_distance(targets: Array[Entity]) -> Array[Entity]:
    var position_comp := Component.get_comp(get_parent(), Position3DComponent) as Position3DComponent
    if not position_comp:
        return targets
    var origin_x := position_comp.position_3d.x
    targets.sort_custom(func(a: Entity, b: Entity) -> bool:
        var a_position_comp := Component.get_comp(a, Position3DComponent) as Position3DComponent
        var b_position_comp := Component.get_comp(b, Position3DComponent) as Position3DComponent
        return absf(a_position_comp.position_3d.x - origin_x) < absf(b_position_comp.position_3d.x - origin_x)
    )
    return targets

func _can_target(entity: Entity) -> bool:
    if not entity is Character:
        return false
    var chomper := get_parent() as Chomper
    var candidate_character := entity as Character
    if not is_instance_valid(candidate_character) or candidate_character.is_queued_for_deletion():
        return false
    var candidate_health_comp := Component.get_comp(candidate_character, HealthComponent) as HealthComponent
    if candidate_health_comp == null or not candidate_health_comp.is_alive() or candidate_character.faction == chomper.faction:
        return false
    if candidate_character.has_tag(&"untargetable"):
        return false
    if candidate_character.has_tag(&"airborne"):
        return false
    if candidate_character.has_tag(&"off_ground"):
        return false
    var candidate_position_comp := Component.get_comp(candidate_character, Position3DComponent) as Position3DComponent
    var candidate_board := candidate_character.context as Board
    if candidate_position_comp != null and candidate_board != null \
            and candidate_position_comp.position_3d.x > candidate_board.get_grid_right_boundary():
        return false
    for target_tag in SKIPPED_TARGET_TAGS:
        if entity.has_tag(target_tag):
            return false
    return true

func _get_gizmo_center() -> Vector3:
    var position_comp := Component.get_comp(get_parent(), Position3DComponent) as Position3DComponent
    if not position_comp:
        return Vector3.ZERO
    return _get_gizmo_box().to_world(
        position_comp.position_3d, (get_parent() as Character).get_mirror_sign() < 0.0,
    ).get_center()

func _get_gizmo_half_extents() -> Vector3:
    return _get_gizmo_box().get_half_extents()

func _get_gizmo_box() -> BoxRange3D:
    return base_query_box.extended_x_positive(BITING_EXTRA_RANGE) \
        if (get_parent() as Chomper).is_biting else base_query_box
