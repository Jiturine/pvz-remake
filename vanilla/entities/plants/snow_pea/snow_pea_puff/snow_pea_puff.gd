class_name SnowPeaPuff extends SaveableParticle

@export var particles: GPUParticles2D

func _ready():
	super._ready()
	if not is_restoring:
		particles.amount_ratio = randf_range(0.6, 1)
	_start_particle(particles)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(particles):
		queue_free()
