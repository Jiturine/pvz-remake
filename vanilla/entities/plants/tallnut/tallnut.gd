class_name Tallnut extends Plant
## 高坚果的贴图、待机动画与动画存档。

@export var cracked_1_texture: Texture2D

@export var cracked_2_texture: Texture2D

@export var face_sprite: Sprite2D

@export var eat_large_particle_position: Marker2D

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    recover_idle_animation()

func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    if animation_tree.active:
        data["idle_position"] = animation_tree.get("parameters/Idle/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    recover_idle_animation()
    animation_tree.set("parameters/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))

func stop_idle_animation() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", 0.0)

func recover_idle_animation() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)

func crack_1() -> void:
    face_sprite.texture = cracked_1_texture

func crack_2() -> void:
    face_sprite.texture = cracked_2_texture
