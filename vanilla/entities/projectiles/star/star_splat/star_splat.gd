class_name StarSplat extends SaveableParticle

@export var splat_particle: GPUParticles2D

@export var splat_bits_particles: GPUParticles2D

func _ready() -> void:
	super._ready()
	if not is_restoring:
		splat_bits_particles.amount_ratio = randf_range(0.6, 1.0)
	_start_particle(splat_particle)
	_start_particle(splat_bits_particles)


func _process(delta: float) -> void:
	super._process(delta)
	for particles in [splat_particle, splat_bits_particles]:
		if not is_particle_effect_finished(particles):
			return
	queue_free()
