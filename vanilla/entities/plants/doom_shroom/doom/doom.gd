class_name DoomEffect extends SaveableParticle
## 毁灭菇爆炸的特效

func _ready() -> void:
	super()
	for particles in _get_particles():
		_start_particle(particles)

func _process(delta: float) -> void:
	super(delta)
	for particles in _get_particles():
		if not is_particle_effect_finished(particles):
			return
	queue_free()
