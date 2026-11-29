class_name UmbrellaLeafComponent extends Component
## 提供叶子保护伞的九宫格防护能力。

## 判断指定格子是否处于保护伞周围的 3×3 防护范围。
func protects_grid(target_coord: Vector2i) -> bool:
    var board := (get_parent() as Entity).context as Board
    if not enabled:
        return false
    var umbrella := get_parent() as UmbrellaLeaf
    var own_coord: Variant = board.find_plant_grid_coord(umbrella)
    if own_coord == null:
        return false
    var offset := target_coord - Vector2i(own_coord)
    return absi(offset.x) <= 1 and absi(offset.y) <= 1

## 阻挡一次空中威胁并播放保护动画。
func reflect_airborne_threat() -> void:
    if not enabled:
        return
    (get_parent() as UmbrellaLeaf).play_block_animation()
