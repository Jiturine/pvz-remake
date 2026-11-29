class_name TangleKelpGrab extends Entity
## 缠绕海草的缠绕效果；自行播放、恢复动画，由 TangleKelpComponent 管理生命周期。

@export var animation_player: AnimationPlayer

@export var animation_tree: AnimationTree

@export var body: EffectLayer

func _ready() -> void:
    animation_tree.active = true
    _update_ground_position()
    _update_water_clip()

func _process(_delta: float) -> void:
    _update_ground_position()
    _update_water_clip()

func _update_ground_position() -> void:
    var zombie := get_parent() as Zombie
    if zombie == null or not zombie.context is Board:
        return
    var board := zombie.context as Board
    var point := (Component.require_comp(zombie, Position3DComponent) as Position3DComponent).position_3d
    point.z = board.get_ground_z(point)
    global_position = board.coord_3d_to_2d(point)

func save() -> Dictionary:
    var data := super.save()
    data["animation_position"] = animation_tree.get("parameters/Grab/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_tree.set("parameters/TimeSeek/seek_request", data["animation_position"])

func _update_water_clip() -> void:
    var zombie := get_parent() as Zombie
    if zombie == null or is_nan(zombie.bottom_clip):
        body.clear_bottom_clip()
    else:
        body.set_bottom_clip(zombie.bottom_clip)
