class_name ThreepeaterLaneMovementComponent extends Component
## 由三线射手发出的豌豆，此组件提供平滑的换行功能

## 侧向豌豆的 Y 逐渐趋近相邻行，使用原版每 tick 乘 0.97 的曲线。
## Z 保持对应头部的发射高度，不参与换行。
const DECAY_PER_TICK := 0.97
const TICKS_PER_SECOND := 100.0
const SNAP_DISTANCE := 0.001

var target_y := 0.0
var y_step_per_tick := 0.0

func _physics_process(delta: float) -> void:
    if not enabled:
        return
    var position_comp := Component.require_comp(get_parent(), Position3DComponent) as Position3DComponent
    var ticks := delta * TICKS_PER_SECOND
    var decay := pow(DECAY_PER_TICK, ticks)
    position_comp.position_3d.y += y_step_per_tick * (1.0 - decay) / (1.0 - DECAY_PER_TICK)
    y_step_per_tick *= decay
    if absf(target_y - position_comp.position_3d.y) <= SNAP_DISTANCE:
        position_comp.position_3d.y = target_y
        disable()

func initialize(data: Dictionary) -> void:
    target_y = data.get("target_y", target_y)
    var start_y: float = data.get("start_y", target_y)
    y_step_per_tick = data.get(
        "y_step_per_tick",
        (target_y - start_y) * (1.0 - DECAY_PER_TICK),
    )

func save() -> Dictionary:
    return {
        "target_y": target_y,
        "y_step_per_tick": y_step_per_tick,
    }

func restore(data: Dictionary) -> void:
    target_y = data.get("target_y", target_y)
    y_step_per_tick = data.get("y_step_per_tick", 0.0)
