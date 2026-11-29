class_name PlanternComponent extends Component
## 路灯花种植时的光晕和音效；光晕随组件保存，由植物节点持有其场景层级。

var _shine: LanternShine

func _ready() -> void:
    (get_parent() as Plantern).placement_finished.connect(_on_placement_finished)

func _on_placement_finished() -> void:
    if not enabled or is_instance_valid(_shine):
        return
    _create_shine()
    Global.audio_manager.play_sfx(&"plantern")

func save() -> Dictionary:
    var data := {}
    if is_instance_valid(_shine):
        data["shine"] = _shine.save()
    return data

func restore(data: Dictionary) -> void:
    if data.has("shine"):
        _create_shine(data["shine"])

func _create_shine(saved_data: Dictionary = {}) -> void:
    var plant := get_parent() as Plantern
    _shine = Global.entity_registry.create(&"lantern_shine") as LanternShine
    if not saved_data.is_empty():
        _shine.restore(saved_data)
    plant.add_child(_shine)
    _shine.position = plant.shine_marker.get_relative_transform_to_parent(plant).origin
