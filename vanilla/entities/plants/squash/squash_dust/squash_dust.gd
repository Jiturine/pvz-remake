class_name SquashDust extends SaveableParticle

@export var left_particles: GPUParticles2D

@export var right_particles: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(left_particles)
	_start_particle(right_particles)


func _process(delta: float) -> void:
	super._process(delta)
	for particles in [left_particles, right_particles]:
		if not is_particle_effect_finished(particles):
			return
	queue_free()
