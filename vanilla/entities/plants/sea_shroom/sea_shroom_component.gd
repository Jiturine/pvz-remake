class_name SeaShroomComponent extends Component
## 管理海蘑菇自身的水面浮动周期和进度。

## 海蘑菇上下浮动的幅度(3D高度)。
const FLOAT_AMPLITUDE := 2.0 / 80.0

## 海蘑菇上下浮动的周期(秒)
var float_period := 2.0

## 当前浮动周期内已经过的时间(秒)。
var float_time := 0.0

func _ready() -> void:
    if not (get_parent() as Entity).is_restoring:
        float_period = randf_range(1.9, 2.1)

func _process(delta: float) -> void:
    var sea_shroom := get_parent() as SeaShroom
    if not enabled or not sea_shroom.placed:
        return
    float_time = fmod(float_time + delta, float_period)
    _apply_floating_height()

func save() -> Dictionary:
    return {"float_period": float_period, "float_time": float_time}

func restore(data: Dictionary) -> void:
    float_period = data.get("float_period", float_period)
    float_time = data.get("float_time", float_time)
    add_post_restore(func(_context: RestoreContext) -> void: _apply_floating_height())

func enter_context(_context: Node) -> void:
    _apply_floating_height()

func _apply_floating_height() -> void:
    var board := (get_parent() as Entity).context as Board
    var sea_shroom := get_parent() as SeaShroom
    var position_comp := Component.require_comp(sea_shroom, Position3DComponent) as Position3DComponent
    var surface := board.get_water_surface_z(position_comp.position_3d)
    var height := surface + sin(float_time * TAU / float_period) * FLOAT_AMPLITUDE
    position_comp.position_3d.z = height
    position_comp.shadow_surface_z = height
    position_comp.calc_position_2d()
