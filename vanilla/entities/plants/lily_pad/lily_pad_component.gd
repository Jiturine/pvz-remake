class_name LilyPadComponent extends Component
## 管理睡莲与同格植物随水面共同浮动的场地逻辑。

## 睡莲上下浮动的幅度(3D高度)
const FLOAT_AMPLITUDE := 2.0 / 80.0

## 睡莲上下浮动的周期
var float_period := 2.0

var float_time := 0.0

func _ready() -> void:
    if not (get_parent() as Entity).is_restoring:
        float_period = randf_range(1.9, 2.1)

func _process(delta: float) -> void:
    var lily_pad := get_parent() as LilyPad
    if not enabled or not lily_pad.placed:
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
    var lily_pad := get_parent() as LilyPad
    var position_comp := Component.require_comp(lily_pad, Position3DComponent) as Position3DComponent
    var coord_value: Variant = board.find_plant_grid_coord(lily_pad)
    if coord_value == null:
        return
    var coord: Vector2i = coord_value
    var height := sin(float_time * TAU / float_period) * FLOAT_AMPLITUDE
    _set_plant_height(position_comp, height)
    for plant in board.get_plants_at(coord):
        if plant == lily_pad:
            continue
        var plant_position_comp := Component.get_comp(plant, Position3DComponent) as Position3DComponent
        if plant_position_comp != null:
            _set_plant_height(plant_position_comp, height)

func _set_plant_height(position_comp: Position3DComponent, height: float) -> void:
    position_comp.position_3d.z = height
    position_comp.shadow_surface_z = height
    position_comp.calc_position_2d()
