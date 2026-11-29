class_name GloomCloud extends SaveableParticle
## 忧郁菇的八方向烟雾

const LIFETIME := 0.36

func _ready() -> void:
    super._ready()
    for particles in _get_particles():
        _start_particle(particles)

func _process(delta: float) -> void:
    super._process(delta)
    if age >= LIFETIME + 0.05:
        queue_free()
