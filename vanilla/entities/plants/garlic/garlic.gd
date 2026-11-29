class_name Garlic extends Plant
## 大蒜

@export var cracked_1_texture: Texture2D

@export var cracked_2_texture: Texture2D

@export var face_sprite: Sprite2D

@export var stems: Node2D

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0 / 12.0, 15.0 / 12.0)
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    data["idle_position"] = animation_tree.get("parameters/Idle/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)
    animation_tree.set("parameters/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))

func crack_1() -> void:
    face_sprite.texture = cracked_1_texture

func crack_2() -> void:
    face_sprite.texture = cracked_2_texture
    stems.hide()
