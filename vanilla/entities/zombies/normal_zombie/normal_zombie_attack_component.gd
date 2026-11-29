class_name NormalZombieAttackComponent extends ZombieBiteAttackComponent
## 管理本类攻击范围与完整的大蒜恶心反应。

## 开始恶心表情和音效的时间（原版第 70 tick，单位：秒）。
var garlic_show_face_time := 0.7

## 开始等待动画混合结束并冻结手臂的时间（秒）。
var garlic_lower_arms_time := 0.9

## 开始换行的时间（原版第 170 tick，单位：秒）。
var garlic_change_row_time := 1.7

## 结束大蒜反应的时间（原版第 270 tick，单位：秒）。
var garlic_recover_time := 2.7

var _garlic_reaction_time := -1.0

func _ready() -> void:
    super._ready()
    get_parent().eat_animation_trigger.connect(_on_eat)

func _process(delta: float) -> void:
    if not enabled:
        return
    var zombie := get_parent() as NormalZombieBase
    if GameplayQuery.is_dying(zombie) or not GameplayQuery.is_alive(zombie):
        finish_garlic_reaction()
        return
    if _garlic_reaction_time >= 0.0:
        _update_garlic_reaction(delta)
        return
    if zombie.has_tag(&"entering_pool"):
        if zombie.is_attacking:
            _resume_movement_animation()
        _target_entity = null
        return
    _update_biting()

func initialize(data: Dictionary) -> void:
    attack_damage = 50
    query_box = BoxRange3D.from_axis_ranges(
        -45.0 / 80.0, 5.0 / 80.0, -0.15, 0.15, 0.0, 110.0 / 80.0,
    )
    super.initialize(data)
    garlic_show_face_time = data.get("garlic_show_face_time", garlic_show_face_time)
    garlic_lower_arms_time = data.get("garlic_lower_arms_time", garlic_lower_arms_time)
    garlic_change_row_time = data.get("garlic_change_row_time", garlic_change_row_time)
    garlic_recover_time = data.get("garlic_recover_time", garlic_recover_time)

func save() -> Dictionary:
    var data := super.save()
    data["garlic_show_face_time"] = garlic_show_face_time
    data["garlic_lower_arms_time"] = garlic_lower_arms_time
    data["garlic_change_row_time"] = garlic_change_row_time
    data["garlic_recover_time"] = garlic_recover_time
    data["garlic_reaction_time"] = _garlic_reaction_time
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    garlic_show_face_time = data["garlic_show_face_time"]
    garlic_lower_arms_time = data["garlic_lower_arms_time"]
    garlic_change_row_time = data["garlic_change_row_time"]
    garlic_recover_time = data["garlic_recover_time"]
    _garlic_reaction_time = data.get("garlic_reaction_time", -1.0)
    add_post_restore(func(_context: RestoreContext) -> void: _restore_garlic_reaction())

func is_biting() -> bool:
    return enabled and get_parent().is_attacking and _garlic_reaction_time < 0.0

func finish_garlic_reaction() -> void:
    if _garlic_reaction_time < 0.0:
        return
    var zombie := get_parent() as NormalZombieBase
    zombie.remove_animation_timescale_modifier(&"garlic_reaction")
    (Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).set_blocked(
        &"garlic_reaction", false
    )
    zombie.set_grossout_face(false)
    _garlic_reaction_time = -1.0

func _on_eat() -> void:
    var zombie := get_parent() as NormalZombieBase
    if not enabled or GameplayQuery.is_dying(zombie) or not GameplayQuery.is_alive(zombie) \
            or _garlic_reaction_time >= 0.0 or zombie.has_tag(&"entering_pool"):
        return
    _bite_current_target()

func _on_bitten_target(target: Character) -> void:
    var board := (get_parent() as Entity).context as Board
    if target.has_tag(&"garlic"):
        _start_garlic_reaction()
    if target.has_tag(&"nut"):
        var marker: Marker2D = get_parent().bite_particle_marker
        var effect_position: Vector2 = marker.global_position if marker else get_parent().global_position
        var particle := Global.entity_registry.create(&"wallnut_eat_small") as WallnutEatSmall
        board.add_effect(particle, effect_position)

func _start_garlic_reaction() -> void:
    if _garlic_reaction_time >= 0.0:
        return
    _garlic_reaction_time = 0.0
    _target_entity = null
    var zombie := get_parent() as NormalZombieBase
    zombie.set_animation_timescale_modifier(&"garlic_reaction", 0.0)
    (Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).set_blocked(
        &"garlic_reaction", true
    )

func _update_garlic_reaction(delta: float) -> void:
    var previous := _garlic_reaction_time
    _garlic_reaction_time += delta
    var zombie := get_parent() as NormalZombieBase

    if previous < garlic_show_face_time and _garlic_reaction_time >= garlic_show_face_time:
        zombie.remove_animation_timescale_modifier(&"garlic_reaction")
        (Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).set_blocked(
            &"garlic_reaction", false
        )
        _resume_movement_animation()
        zombie.set_grossout_face(true)
        _play_yuck()

    # 贴图等离散轨道不会像位置那样连续混合。必须等 AnimationTree 确认
    # Eat -> Walk 已结束再冻结，否则可能把 outerarm_hand2 留在画面上。
    if _garlic_reaction_time >= garlic_lower_arms_time \
            and _garlic_reaction_time < garlic_change_row_time \
            and _animation_transition_finished(zombie):
        zombie.set_animation_timescale_modifier(&"garlic_reaction", 0.0)
        (Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).set_blocked(
            &"garlic_reaction", true
        )

    if previous < garlic_change_row_time and _garlic_reaction_time >= garlic_change_row_time:
        zombie.remove_animation_timescale_modifier(&"garlic_reaction")
        (Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).set_blocked(
            &"garlic_reaction", false
        )
        _start_row_change(zombie)

    if _garlic_reaction_time >= garlic_recover_time:
        finish_garlic_reaction()

func _animation_transition_finished(zombie: NormalZombieBase) -> bool:
    var playback := zombie.animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    return not playback or playback.get_fading_from_node().is_empty()

## 恢复大蒜反应对应的动画与移动阻塞。
func _restore_garlic_reaction() -> void:
    if _garlic_reaction_time < 0.0:
        return
    var zombie := get_parent() as NormalZombieBase
    var frozen := _garlic_reaction_time < garlic_show_face_time \
            or (_garlic_reaction_time >= garlic_lower_arms_time \
            and _garlic_reaction_time < garlic_change_row_time \
            and _animation_transition_finished(zombie))
    (Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent).set_blocked(
        &"garlic_reaction", frozen
    )
    if frozen:
        zombie.set_animation_timescale_modifier(&"garlic_reaction", 0.0)
    else:
        zombie.remove_animation_timescale_modifier(&"garlic_reaction")
    zombie.set_grossout_face(_garlic_reaction_time >= garlic_show_face_time)

func _start_row_change(zombie: Zombie) -> void:
    var movement_comp := Component.require_comp(zombie, NormalZombieMovementComponent) as NormalZombieMovementComponent
    movement_comp.move_to_adjacent_row(100.0 / 80.0)

func _resume_movement_animation() -> void:
    var movement_comp := Component.require_comp(get_parent(), NormalZombieMovementComponent) as NormalZombieMovementComponent
    movement_comp.resume_movement_animation()

func _update_biting() -> void:
    var zombie := get_parent() as NormalZombieBase
    if _is_current_target_valid(zombie):
        if _try_use_ladder(_target_entity):
            _target_entity = null
            return
        _retarget_to_preferred_plant_layer()
        (get_parent() as NormalZombieBase).start_attack()
        return
    _target_entity = null

    var target := _detect_target()
    if target:
        if _try_use_ladder(target):
            return
        (get_parent() as NormalZombieBase).start_attack()
        _target_entity = target
    elif zombie.is_attacking:
        _resume_movement_animation()
        _target_entity = null

# 梯子接管移动时放弃啃咬，明确依赖本类移动组件。
func _try_use_ladder(target: Character) -> bool:
    var movement_comp := Component.require_comp(get_parent(), NormalZombieMovementComponent) as NormalZombieMovementComponent
    return movement_comp.yield_to_ladder(target)
