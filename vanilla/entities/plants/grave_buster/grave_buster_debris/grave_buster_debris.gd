class_name GraveBusterDebris extends SaveableParticle
# 墓碑吞噬者啃食过程中的残渣粒子

const SINK_DISTANCE := 30.0
const EMITTER_Y := -14.0

@export var particles: GPUParticles2D

var eating_progress := 0.0

func _ready() -> void:
    super._ready()
    set_eating_progress(eating_progress)
    _start_particle(particles)

func save() -> Dictionary:
    var data := super.save()
    data["eating_progress"] = eating_progress
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    eating_progress = data.get("eating_progress", 0.0)

func set_eating_progress(value: float) -> void:
    eating_progress = clampf(value, 0.0, 1.0)
    particles.position.y = EMITTER_Y + SINK_DISTANCE * eating_progress
    particles.modulate.a = 1.0 - clampf(inverse_lerp(0.92, 1.0, eating_progress), 0.0, 1.0)
