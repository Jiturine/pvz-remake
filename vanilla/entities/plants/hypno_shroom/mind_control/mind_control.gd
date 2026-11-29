class_name MindControl extends SaveableParticle
## 被魅惑时的粒子效果

const DURATION := 0.4

@export var particles: GPUParticles2D

func _ready() -> void:
    super._ready()
    _start_particle(particles)
    _apply_system_alpha()
    if age >= DURATION:
        queue_free()

func _process(delta: float) -> void:
    super._process(delta)
    _apply_system_alpha()
    if age >= DURATION:
        queue_free()

func _apply_system_alpha() -> void:
    var progress := clampf(age / DURATION, 0.0, 1.0)
    var alpha: float
    if progress < 0.1:
        alpha = lerpf(0.0, 0.7, progress / 0.1)
    elif progress < 0.85:
        alpha = 0.7
    else:
        alpha = lerpf(0.7, 0.0, (progress - 0.85) / 0.15)
    particles.modulate.a = alpha
