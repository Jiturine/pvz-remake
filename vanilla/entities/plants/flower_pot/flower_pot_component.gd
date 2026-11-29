class_name FlowerPotComponent extends Component
## 根据同格上层植物通知花盆本体暂停或恢复摆动。

func enter_context(context_node: Node) -> void:
    var board := context_node as Board
    if not board.plant_grid_changed.is_connected(_on_plant_grid_changed):
        board.plant_grid_changed.connect(_on_plant_grid_changed)
    _sync_covered_visual()

func exit_context() -> void:
    var board := (get_parent() as Entity).context as Board
    if board != null and board.plant_grid_changed.is_connected(_on_plant_grid_changed):
        board.plant_grid_changed.disconnect(_on_plant_grid_changed)

func _on_plant_grid_changed(coord: Vector2i) -> void:
    var board := (get_parent() as Entity).context as Board
    var flower_pot := get_parent() as FlowerPot
    if board.find_plant_grid_coord(flower_pot) == coord:
        _sync_covered_visual()

func _sync_covered_visual() -> void:
    var board := (get_parent() as Entity).context as Board
    if board == null:
        return
    var flower_pot := get_parent() as FlowerPot
    var coord_value: Variant = board.find_plant_grid_coord(flower_pot)
    if coord_value == null:
        return
    var plants := board.get_plants_at(coord_value as Vector2i)
    var covered := plants.any(func(plant: Plant) -> bool: return plant != flower_pot)
    flower_pot.animation_timescale = 0.0 if covered else flower_pot.idle_time_scale
