class_name LanternShine extends SaveableParticle
### 路灯花光晕

@export var counterclockwise: GPUParticles2D

@export var clockwise: GPUParticles2D

func _ready() -> void:
    super()
    if not is_restoring:
        age = counterclockwise.lifetime
    _start_emitter(counterclockwise, 0)
    _start_emitter(clockwise, 1)

func _start_emitter(particles: GPUParticles2D, seed_offset: int) -> void:
    particles.emitting = false
    particles.use_fixed_seed = true
    particles.seed = seed + seed_offset
    particles.preprocess = age
    particles.emitting = true
    particles.restart(true)
