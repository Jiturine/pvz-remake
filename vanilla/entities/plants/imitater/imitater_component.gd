class_name ImitaterComponent extends Component

var target_scenario: StringName = &"classic"
## 维护模仿者的等待、目标植物和完成变身后的场地替换。

## 种下后开始播放变身动画前的等待时间(秒)
var morph_delay := 2.0

## 最终变成的植物实体 ID
var imitated_entity: StringName

var _morph_delay_remaining := 2.0

func _ready() -> void:
    var imitater := get_parent() as Imitater
    imitater.animation_explode_end.connect(_on_animation_explode_end)
    imitater.animation_morph_effect.connect(_on_animation_morph_effect)

func _process(delta: float) -> void:
    var imitater := get_parent() as Imitater
    if not enabled or not imitater.placed \
            or imitater.animation_state != Imitater.AnimationState.Idle:
        return
    _morph_delay_remaining = maxf(_morph_delay_remaining - delta, 0.0)
    if _morph_delay_remaining <= 0.0:
        imitater.play_morph_animation()

func initialize(data: Dictionary) -> void:
    super(data)
    morph_delay = data.get("morph_delay", morph_delay)
    imitated_entity = data.get("imitated_entity", imitated_entity)
    target_scenario = data.get("target_scenario", target_scenario)
    _morph_delay_remaining = morph_delay

func save() -> Dictionary:
    return {
        "morph_delay": morph_delay,
        "imitated_entity": imitated_entity,
        "target_scenario": target_scenario,
        "morph_delay_remaining": _morph_delay_remaining,
    }

func restore(data: Dictionary) -> void:
    target_scenario = data["target_scenario"]
    morph_delay = data.get("morph_delay", morph_delay)
    imitated_entity = data.get("imitated_entity", imitated_entity)
    _morph_delay_remaining = data.get("morph_delay_remaining", morph_delay)

# 变身完成后替换同一格中的植物，沿用三维位置、承载面和种植槽。
func _on_animation_explode_end() -> void:
    var imitater := get_parent() as Imitater
    if not enabled or imitater.animation_state != Imitater.AnimationState.Explode \
            or imitated_entity.is_empty():
        return
    var source_position_comp := Component.require_comp(imitater, Position3DComponent) as Position3DComponent
    var board := (get_parent() as Entity).context as Board
    var target := Global.entity_registry.create(imitated_entity, target_scenario) as Plant
    if target == null:
        return
    var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
    target_position_comp.position_3d = source_position_comp.position_3d
    target_position_comp.shadow_surface_z = source_position_comp.shadow_surface_z
    var source_cells_comp := Component.require_comp(imitater, GridOccupancyComponent) as GridOccupancyComponent
    var target_cells_comp := Component.get_comp(target, GridOccupancyComponent) as GridOccupancyComponent
    if not source_cells_comp.cells.is_empty() and (target_cells_comp == null \
            or not board.can_register_cells(target, source_cells_comp.cells, [imitater])):
        target.free()
        return
    if target_cells_comp != null:
        target_cells_comp.set_cells(source_cells_comp.cells)
    board.begin_grid_update()
    board.remove_plant_entity(imitater)
    board.add_entity(target)
    var battle := Global.game.get_battle_for(board)
    target.set_environment_sleeping(battle != null and battle.config.mushrooms_sleep)
    target.place()
    target.set_imitated(true)
    imitater.queue_free()
    board.end_grid_update()

## 烟雾时机由本体动画轨道提供，玩法组件只负责创建效果。
func _on_animation_morph_effect() -> void:
    var board := (get_parent() as Entity).context as Board
    var imitater := get_parent() as Imitater
    if not enabled or imitater.animation_state != Imitater.AnimationState.Explode:
        return
    if imitater.morph_effect_marker == null:
        push_warning("模仿者缺少 morph_effect_marker，无法生成变身粒子")
        return
    var effect := Global.entity_registry.create(&"imitater_morph", &"classic") as ImitaterMorph
    board.add_effect(effect, imitater.morph_effect_marker.global_position)
